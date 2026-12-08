import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:path_provider/path_provider.dart';

class Seg {
  double start;
  double end;
  String text;
  String lang;
  Seg(this.start, this.end, this.text, this.lang);
  factory Seg.fromJson(Map<String, dynamic> j) => Seg((j['start'] as num).toDouble(), (j['end'] as num).toDouble(), j['text'] as String, (j['lang'] ?? 'fa') as String);
  Map<String, dynamic> toJson() => {'start': start, 'end': end, 'text': text, 'lang': lang};
  Seg copy() => Seg(start, end, text, lang);
}

String detectLang(String text) {
  var fa = 0, en = 0;
  final ar = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');
  final la = RegExp(r'[A-Za-z]');
  for (final w in text.split(RegExp(r'\s+'))) {
    final a = ar.allMatches(w).length, l = la.allMatches(w).length;
    if (a > l) {
      fa++;
    } else if (l > a) {
      en++;
    }
  }
  return en > fa ? 'en' : 'fa';
}

class SubStyle {
  String effect;
  String font;
  double sizePct; // % of video height
  int? color; // ARGB, null => effect default
  double px, py, rot, speed;
  SubStyle({this.effect = 'classic', this.font = 'Vazirmatn', this.sizePct = 5, this.color, this.px = 50, this.py = 78, this.rot = 0, this.speed = 1});
  factory SubStyle.fromJson(Map<String, dynamic> j) => SubStyle(
        effect: j['effect'] ?? 'classic',
        font: j['font'] ?? 'Vazirmatn',
        sizePct: (j['sizePct'] ?? 5).toDouble(),
        color: j['color'],
        px: (j['px'] ?? 50).toDouble(),
        py: (j['py'] ?? 78).toDouble(),
        rot: (j['rot'] ?? 0).toDouble(),
        speed: (j['speed'] ?? 1).toDouble(),
      );
  Map<String, dynamic> toJson() => {'effect': effect, 'font': font, 'sizePct': sizePct, 'color': color, 'px': px, 'py': py, 'rot': rot, 'speed': speed};
  Color? get colorOrNull => color == null ? null : Color(color!);
}

class Project {
  String id;
  String title;
  String assetId; // the video stays in the phone gallery; it is never uploaded or stored on the server
  double duration;
  List<Seg> segs;
  SubStyle style;
  DateTime created;
  String? exportAssetId;
  Project({required this.id, required this.title, required this.assetId, required this.duration, required this.segs, required this.style, required this.created, this.exportAssetId});
  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: j['id'],
        title: j['title'],
        assetId: j['assetId'],
        duration: (j['duration'] as num).toDouble(),
        segs: (j['segs'] as List).map((e) => Seg.fromJson(e)).toList(),
        style: SubStyle.fromJson(j['style']),
        created: DateTime.parse(j['created']),
        exportAssetId: j['exportAssetId'],
      );
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'assetId': assetId, 'duration': duration, 'segs': segs.map((e) => e.toJson()).toList(), 'style': style.toJson(), 'created': created.toIso8601String(), 'exportAssetId': exportAssetId};
}

class ProjectStore {
  List<Project> items = [];
  Future<File> _file() async => File('${(await getApplicationDocumentsDirectory()).path}/projects.json');
  Future<void> load() async {
    try {
      final f = await _file();
      if (await f.exists()) {
        items = (jsonDecode(await f.readAsString()) as List).map((e) => Project.fromJson(e)).toList();
        items.sort((a, b) => b.created.compareTo(a.created));
      }
    } catch (_) {
      items = [];
    }
  }

  Future<void> save() async => (await _file()).writeAsString(jsonEncode(items.map((e) => e.toJson()).toList()));
  Future<void> upsert(Project p) async {
    final i = items.indexWhere((e) => e.id == p.id);
    if (i >= 0) {
      items[i] = p;
    } else {
      items.insert(0, p);
    }
    await save();
  }

  Future<void> remove(String id) async {
    items.removeWhere((e) => e.id == id);
    await save();
  }
}
