import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../core/config.dart';

/// Keeps a directory with every usable font file so FFmpeg/libass can find them (fontsdir),
/// and registers user-imported fonts with Flutter for the live preview.
class FontManager {
  static final Map<String, String> custom = {}; // family -> file path

  static Future<Directory> dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/fonts');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<void> prepare() async {
    final d = await dir();
    for (final f in kFonts) {
      for (final name in {f[3] as String, f[4] as String}) {
        final file = File('${d.path}/$name');
        if (!await file.exists()) {
          final data = await rootBundle.load('assets/fonts/$name');
          await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
        }
      }
    }
    // re-register previously imported fonts
    final meta = File('${d.path}/custom.json');
    if (await meta.exists()) {
      final m = jsonDecode(await meta.readAsString()) as Map<String, dynamic>;
      for (final e in m.entries) {
        if (await File(e.value).exists()) {
          custom[e.key] = e.value;
          await _register(e.key, await File(e.value).readAsBytes());
        }
      }
    }
  }

  static Future<void> _register(String family, Uint8List bytes) async {
    final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }

  /// Import a .ttf/.otf; returns the family name read from the font file itself.
  static Future<String?> importFont(String path) async {
    final bytes = await File(path).readAsBytes();
    final family = readFamily(bytes);
    if (family == null) return null;
    final d = await dir();
    final dst = '${d.path}/custom_${family.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}.${path.toLowerCase().endsWith('.otf') ? 'otf' : 'ttf'}';
    await File(dst).writeAsBytes(bytes, flush: true);
    custom[family] = dst;
    await File('${d.path}/custom.json').writeAsString(jsonEncode(custom));
    await _register(family, bytes);
    return family;
  }

  /// Minimal sfnt 'name' table reader (nameID 16 preferred, else 1). Returns null for unsupported files (e.g. .ttc).
  static String? readFamily(Uint8List b) {
    try {
      final bd = ByteData.sublistView(b);
      final n = bd.getUint16(4);
      int? off;
      for (var i = 0; i < n; i++) {
        final p = 12 + i * 16;
        if (String.fromCharCodes(b.sublist(p, p + 4)) == 'name') off = bd.getUint32(p + 8);
      }
      if (off == null) return null;
      final count = bd.getUint16(off + 2), so = bd.getUint16(off + 4);
      String? best;
      for (var i = 0; i < count; i++) {
        final r = off + 6 + i * 12;
        final plat = bd.getUint16(r), id = bd.getUint16(r + 6), len = bd.getUint16(r + 8), o = bd.getUint16(r + 10);
        if (id != 1 && id != 16) continue;
        final raw = b.sublist(off + so + o, off + so + o + len);
        String s;
        if (plat == 3 || plat == 0) {
          final cu = <int>[];
          for (var k = 0; k + 1 < raw.length; k += 2) {
            cu.add((raw[k] << 8) | raw[k + 1]);
          }
          s = String.fromCharCodes(cu);
        } else {
          s = String.fromCharCodes(raw);
        }
        if (id == 16) return s;
        best ??= s;
      }
      return best;
    } catch (_) {
      return null;
    }
  }
}
