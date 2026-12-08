import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/models.dart';
import '../render/effects.dart';

/// Live subtitle preview. Mirrors what the ASS exporter draws (same effect data, same percentages).
class SubtitleOverlay extends StatelessWidget {
  final Seg seg;
  final double t; // playback time in seconds
  final SubStyle st;
  final Size box; // preview size of the video
  const SubtitleOverlay({super.key, required this.seg, required this.t, required this.st, required this.box});

  @override
  Widget build(BuildContext context) {
    final e = fxOf(st.effect);
    final fs = st.sizePct / 100 * box.height;
    final k = box.height / 720;
    final dt = math.max(0.0, (t - seg.start) * st.speed);
    final color = st.colorOrNull ?? Color(e.color);
    final hiC = Color(e.hi ?? (st.color ?? e.color));
    final rtl = detectLang(seg.text) == 'fa';
    final dir = rtl ? TextDirection.rtl : TextDirection.ltr;

    double opacity = 1, scale = 1, dy = 0;
    switch (e.anim) {
      case 'fade':
        opacity = (dt / .25).clamp(0.0, 1.0) * ((seg.end - t) / .15).clamp(0.0, 1.0);
        break;
      case 'pop':
        scale = dt < .18 ? 1.15 * dt / .18 : (dt < .3 ? 1.15 - .15 * (dt - .18) / .12 : 1.0);
        break;
      case 'zoom':
        final p = (dt / .25).clamp(0.0, 1.0);
        scale = 3 - 2 * p;
        opacity = p;
        break;
      case 'slide':
        final p = (dt / .25).clamp(0.0, 1.0);
        dy = (1 - p) * .04 * box.height;
        opacity = (dt / .15).clamp(0.0, 1.0);
        break;
    }
    if (e.anim == 'hl' && e.pop) scale = dt < .15 ? .6 + .45 * dt / .15 : (dt < .26 ? 1.05 - .05 * (dt - .15) / .11 : 1.0);

    final shadows = <Shadow>[
      if (e.shadow > 0) Shadow(color: Color(e.shadowC ?? 0xAA000000), offset: Offset(e.shadow * k, e.shadow * k)),
      if (e.glow != null) ...[Shadow(color: Color(e.glow!), blurRadius: fs * .5), Shadow(color: Color(e.glow!), blurRadius: fs * .25)],
    ];
    TextStyle base(Color c) => TextStyle(fontFamily: st.font, fontSize: fs, fontWeight: FontWeight.w800, color: e.hollow ? Colors.transparent : c, height: 1.35, shadows: shadows);
    final strokeW = e.box != null ? 0.0 : e.sw * k * 2;
    Widget word(String w, Color c) {
      final fill = Text(w, style: base(c));
      if (strokeW <= 0) return fill;
      return Stack(children: [
        Text(w, style: base(c).copyWith(color: null, shadows: const [], foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = strokeW..strokeJoin = StrokeJoin.round..color = Color(e.stroke ?? 0xFF000000))),
        fill,
      ]);
    }

    Widget content;
    if (e.anim == 'kf' || e.anim == 'hl' || e.anim == 'type') {
      final words = seg.text.trim().split(RegExp(r'\s+'));
      final w = words.map((x) => math.max(1, x.length)).toList();
      final tot = w.reduce((a, b) => a + b);
      final budget = math.max(0.2, seg.end - seg.start) * .9;
      final el = (t - seg.start) * (e.anim == 'type' ? st.speed : 1.0);
      var acc = 0.0, idx = -1;
      for (var i = 0; i < words.length; i++) {
        if (el >= acc) idx = i;
        acc += budget * w[i] / tot;
      }
      content = Wrap(
        alignment: WrapAlignment.center,
        textDirection: dir,
        spacing: fs * .25,
        children: [
          for (var i = 0; i < words.length; i++)
            Opacity(
              opacity: e.anim == 'type' && i > idx ? 0 : 1,
              child: word(words[i], e.anim == 'kf' ? (i <= idx ? hiC : color) : (e.anim == 'hl' ? (i == idx ? hiC : color) : color)),
            ),
        ],
      );
    } else {
      final fill = Text(seg.text, textAlign: TextAlign.center, textDirection: dir, style: base(color));
      content = strokeW <= 0
          ? fill
          : Stack(children: [
              Text(seg.text, textAlign: TextAlign.center, textDirection: dir, style: base(color).copyWith(color: null, shadows: const [], foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = strokeW..strokeJoin = StrokeJoin.round..color = Color(e.stroke ?? 0xFF000000))),
              fill,
            ]);
    }
    if (e.box != null) {
      content = Container(padding: EdgeInsets.symmetric(horizontal: fs * .3, vertical: fs * .08), decoration: BoxDecoration(color: Color(e.box!), borderRadius: BorderRadius.circular(fs * .18)), child: content);
    }
    return Positioned(
      left: st.px / 100 * box.width,
      top: st.py / 100 * box.height + dy,
      child: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.width * .88),
          child: Transform.rotate(angle: st.rot * math.pi / 180, child: Opacity(opacity: opacity, child: Transform.scale(scale: scale, child: content))),
        ),
      ),
    );
  }
}

/// Small static sample of an effect (shown in the effects grid).
class FxSample extends StatelessWidget {
  final String fxId;
  final SubStyle base;
  const FxSample(this.fxId, this.base, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = SubStyle(effect: fxId, font: base.font, sizePct: 22, color: base.color, px: 50, py: 50);
    final sg = Seg(0, 2, 'متن Aa', 'fa');
    return SizedBox(
      height: 54,
      child: LayoutBuilder(builder: (c, b) => Stack(clipBehavior: Clip.hardEdge, children: [SubtitleOverlay(seg: sg, t: 1.5, st: st, box: Size(b.maxWidth, 54))])),
    );
  }
}
