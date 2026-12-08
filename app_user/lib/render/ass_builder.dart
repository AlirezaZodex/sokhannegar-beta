import 'dart:math' as math;
import '../core/models.dart';
import 'effects.dart';

/// Dart port of tools/ass_reference.py (verified with ffmpeg + libass on 32 renders).
/// Persian lines are wrapped in RLE..PDF because libass defaults to an LTR paragraph.
String _c(int argb, [int alpha = 0]) {
  String h(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
  return '&H${h(alpha)}${h(argb & 255)}${h((argb >> 8) & 255)}${h((argb >> 16) & 255)}';
}

String _t(double sec) {
  final cs = (sec * 100).round();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${cs ~/ 360000}:${p(cs ~/ 6000 % 60)}:${p(cs ~/ 100 % 60)}.${p(cs % 100)}';
}

String _esc(String s) => s.replaceAll('\\', '\\\\').replaceAll('{', '(').replaceAll('}', ')').replaceAll('\n', '\\N');

String buildAss(List<Seg> segs, int w, int h, SubStyle st, {String? fontFamilyOverride}) {
  final e = fxOf(st.effect);
  final fs = math.max(12, (h * st.sizePct / 100).round());
  final main = st.color ?? e.color;
  final hi = e.hi ?? main;
  final bord = (e.sw * h / 720 * 10).round() / 10;
  final shad = (e.shadow * h / 720 * 10).round() / 10;
  final box = e.box;
  final outc = box != null ? _c(box) : _c(e.stroke ?? 0xFF000000);
  final backc = box != null ? _c(box) : _c(e.shadowC ?? 0xFF000000, e.shadowC != null ? 0 : 100);
  final primA = e.hollow ? 0xFF : 0;
  final sp = math.max(0.25, st.speed);
  final font = fontFamilyOverride ?? st.font;
  final ml = (w * 0.06).round();
  final sb = StringBuffer()
    ..writeln('[Script Info]\nScriptType: v4.00+\nPlayResX: $w\nPlayResY: $h\nWrapStyle: 0\nScaledBorderAndShadow: yes\n')
    ..writeln('[V4+ Styles]')
    ..writeln('Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding')
    ..writeln('Style: Main,$font,$fs,${_c((e.anim == 'kf' || e.anim == 'hl') ? hi : main, primA)},${_c(main)},$outc,$backc,-1,0,0,0,100,100,0,0,${box != null ? 3 : 1},${box != null ? (fs * 0.18).toStringAsFixed(1) : bord},${box != null ? 0 : shad},5,$ml,$ml,20,1\n')
    ..writeln('[Events]')
    ..writeln('Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text');
  final x = (w * st.px / 100).round(), y = (h * st.py / 100).round();
  for (final s in segs) {
    final raw = s.text.trim();
    if (raw.isEmpty) continue;
    final text = _esc(raw);
    final rtl = detectLang(raw) == 'fa';
    final dur = math.max(0.2, s.end - s.start);
    var tags = '\\pos($x,$y)';
    if (st.rot != 0) tags += '\\frz${(-st.rot).round()}';
    if (st.color != null && ((st.color! >> 24) & 255) < 255) tags += '\\1a&H${(255 - ((st.color! >> 24) & 255)).toRadixString(16).padLeft(2, '0').toUpperCase()}&';
    var body = text;
    final a = e.anim;
    int ms(double v) => (v / sp).round();
    if (a == 'fade' || e.glow != null) tags += '\\fad(${ms(250)},${ms(150)})';
    if (a == 'pop') tags += '\\fscx0\\fscy0\\t(0,${ms(180)},\\fscx115\\fscy115)\\t(${ms(180)},${ms(300)},\\fscx100\\fscy100)';
    if (a == 'zoom') tags += '\\fscx300\\fscy300\\alpha&HFF&\\t(0,${ms(250)},\\fscx100\\fscy100\\alpha&H00&)';
    if (a == 'slide') {
      tags = tags.replaceFirst('\\pos($x,$y)', '\\move($x,${(y + h * 0.04).round()},$x,$y,0,${ms(250)})') + '\\fad(${ms(150)},0)';
    }
    if (a == 'kf' || a == 'hl' || a == 'type') {
      final words = text.split(' ');
      final weights = words.map((w) => math.max(1, w.length)).toList();
      final tot = weights.reduce((p, q) => p + q);
      final budget = dur * 100 * 0.9;
      final parts = <String>[];
      for (var i = 0; i < words.length; i++) {
        final base = budget * weights[i] / tot;
        final k = math.max(1, (a == 'type' ? base / sp : base).round());
        parts.add('{\\${a == 'kf' ? 'kf' : 'k'}$k}${words[i]}');
      }
      body = parts.join(' ');
      if (a == 'type') tags += '\\2a&HFF&';
      if (a == 'hl' && e.pop) tags += '\\fscx60\\fscy60\\t(0,${ms(150)},\\fscx105\\fscy105)\\t(${ms(150)},${ms(260)},\\fscx100\\fscy100)';
    }
    if (rtl) body = '\u202b$body\u202c';
    final t0 = _t(s.start), t1 = _t(s.end);
    if (e.glow != null) sb.writeln('Dialogue: 0,$t0,$t1,Main,,0,0,0,,{$tags\\blur10\\bord8\\3c${_c(e.glow!)}\\1a&HFF&}$body');
    sb.writeln('Dialogue: 1,$t0,$t1,Main,,0,0,0,,{$tags}$body');
  }
  return sb.toString();
}
