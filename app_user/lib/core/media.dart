import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Size;
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'app_state.dart';
import 'config.dart';
import 'models.dart';
import '../render/ass_builder.dart';
import '../render/font_manager.dart';

class NoAudioError implements Exception {}

/// Audio-only pipeline: the video never leaves the phone. Only a small mono AAC track is uploaded;
/// the server deletes it right after transcription.
class Pipeline {
  final AppState app = AppState.I;
  CancelToken? _cancel;
  String? jobId;
  bool cancelled = false;

  Future<String> extractAudio(File video) async {
    final tmp = await getTemporaryDirectory();
    final out = '${tmp.path}/sn_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
    final session = await FFmpegKit.execute('-y -i "${video.path}" -vn -ac 1 -ar 16000 -c:a aac -b:a 48k "$out"');
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      final logs = (await session.getAllLogsAsString()) ?? '';
      if (logs.contains('does not contain any stream') || logs.contains('matches no streams')) throw NoAudioError();
      throw Exception('Audio extraction failed');
    }
    return out;
  }

  Future<String> upload(String audioPath, double durationSec, void Function(double) onProgress) async {
    _cancel = CancelToken();
    final r = await app.api.upload('/api/jobs/transcribe', {'duration_sec': durationSec.toString()}, {'audio': audioPath}, onProgress: onProgress, cancel: _cancel);
    jobId = r['id'] as String;
    return jobId!;
  }

  Future<List<Seg>> waitForResult(void Function(int) onProgress) async {
    while (!cancelled) {
      await Future.delayed(const Duration(seconds: 2));
      final j = await app.api.get('/api/jobs/$jobId');
      onProgress((j['progress'] ?? 0) as int);
      switch (j['status']) {
        case 'ready':
          return (j['segments'] as List).map((e) => Seg.fromJson(e)).toList();
        case 'failed':
          throw Exception(j['error'] ?? 'Transcription failed');
        case 'cancelled':
          throw Exception('cancelled');
      }
    }
    throw Exception('cancelled');
  }

  Future<void> cancel() async {
    cancelled = true;
    _cancel?.cancel();
    if (jobId != null) {
      try {
        await app.api.post('/api/jobs/$jobId/cancel');
      } catch (_) {}
    }
  }
}

class ExportResult {
  final String? assetId;
  final String? error;
  ExportResult(this.assetId, this.error);
}

class Exporter {
  static bool _running = false;
  static void cancel() => FFmpegKit.cancel();

  /// quality = short side in pixels (720 / 1080). Output keeps the original aspect ratio.
  static Future<ExportResult> run(Project p, File src, Size displaySize, int quality, int fps, void Function(double) onProgress) async {
    if (_running) return ExportResult(null, 'busy');
    _running = true;
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final assPath = '${tmp.path}/sn_$stamp.ass';
    final outPath = '${tmp.path}/SokhanNegar_$stamp.mp4';
    try {
      final short = math.min(displaySize.width, displaySize.height);
      final s = math.min(1.0, quality / short);
      int even(double v) => math.max(2, (v * s / 2).round() * 2);
      final ow = even(displaySize.width), oh = even(displaySize.height);
      await File(assPath).writeAsString(buildAss(p.segs, ow, oh, p.style));
      final fonts = (await FontManager.dir()).path;
      final done = Completer<bool>();
      await FFmpegKit.executeAsync(
        '-y -i "${src.path}" -vf scale=$ow:$oh,ass=$assPath:fontsdir=$fonts -r $fps -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart "$outPath"',
        (session) async => done.complete(ReturnCode.isSuccess(await session.getReturnCode())),
        null,
        (stats) {
          final ms = stats.getTime();
          if (ms > 0 && p.duration > 0) onProgress(math.min(0.99, ms / 1000 / p.duration));
        },
      );
      if (!await done.future) return ExportResult(null, 'ffmpeg');
      // verify the file before declaring success
      final info = await FFprobeKit.getMediaInformation(outPath);
      final dur = double.tryParse(info.getMediaInformation()?.getDuration() ?? '') ?? 0;
      final streams = info.getMediaInformation()?.getStreams() ?? [];
      final hasV = streams.any((e) => e.getType() == 'video');
      final hasA = streams.any((e) => e.getType() == 'audio');
      if (!hasV || dur < p.duration - 1.5 || dur > p.duration + 1.5) return ExportResult(null, 'verify');
      final asset = await PhotoManager.editor.saveVideo(File(outPath), title: 'SokhanNegar_$stamp.mp4');
      onProgress(1);
      if (!hasA) {
        // silent source video is allowed; nothing to do
      }
      return ExportResult(asset.id, null);
    } catch (e) {
      return ExportResult(null, e.toString());
    } finally {
      _running = false;
      for (final f in [assPath, outPath]) {
        try {
          await File(f).delete();
        } catch (_) {}
      }
    }
  }
}

class UpdateInfo {
  final Map<String, dynamic> j;
  UpdateInfo(this.j);
  bool get available => j['update_available'] == true;
  bool get mandatory => j['mandatory'] == true;
  String get name => (j['version_name'] ?? '') as String;
  String get notes => (j['release_notes'] ?? '') as String;
}

class UpdateService {
  static Future<UpdateInfo?> check() async {
    try {
      final r = await AppState.I.api.get('/api/app/update/check', q: {'version_code': kVersionCode});
      return UpdateInfo(r as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Downloads the APK, verifies its SHA-256 against the server manifest, then asks Android to install it
  /// (the user must confirm; no silent install). Android itself refuses APKs signed with a different key.
  static Future<String?> downloadAndInstall(UpdateInfo u, void Function(double) onProgress) async {
    final tmp = await getTemporaryDirectory();
    final path = '${tmp.path}/SokhanNegar-update.apk';
    try {
      await AppState.I.api.download(u.j['apk_url'] as String, path, onProgress: onProgress);
      final digest = (await sha256.bind(File(path).openRead()).first).toString();
      if (digest != u.j['apk_sha256']) {
        await File(path).delete();
        return 'verify';
      }
      final r = await OpenFilex.open(path, type: 'application/vnd.android.package-archive');
      return r.type == ResultType.done ? null : r.message;
    } catch (e) {
      return e.toString();
    }
  }
}
