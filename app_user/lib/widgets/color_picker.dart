import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';

/// App-themed colour picker: saturation/brightness square, hue + opacity bars, HEX field, brightness, presets, new-vs-old preview.
class ColorPickerPanel extends StatefulWidget {
  final Color initial;
  final ValueChanged<Color> onChanged;
  const ColorPickerPanel({super.key, required this.initial, required this.onChanged});
  @override
  State<ColorPickerPanel> createState() => _CP();
}

class _CP extends State<ColorPickerPanel> {
  late HSVColor hsv = HSVColor.fromColor(widget.initial);
  late Color old = widget.initial;
  final hex = TextEditingController();
  final bri = TextEditingController();
  static const presets = [0xFFFFFFFF, 0xFFFDE047, 0xFFFB923C, 0xFFEF4444, 0xFFEC4899, 0xFFA855F7, 0xFF6366F1, 0xFF3B82F6, 0xFF22D3EE, 0xFF4ADE80];

  @override
  void initState() {
    super.initState();
    _sync();
  }

  void _sync() {
    final c = hsv.toColor();
    final rgb = (c.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    if (hex.text.toUpperCase() != rgb) hex.text = rgb;
    final b = (hsv.value * 100).round().toString();
    if (bri.text != b) bri.text = b;
  }

  void _set(HSVColor v) {
    setState(() => hsv = v);
    _sync();
    widget.onChanged(v.toColor());
  }

  Widget _bar({required Widget track, required double pos, required ValueChanged<double> onPos, required Color thumb}) {
    return LayoutBuilder(builder: (c, b) {
      void upd(Offset o) => onPos((o.dx / b.maxWidth).clamp(0.0, 1.0));
      return GestureDetector(
        onPanDown: (d) => upd(d.localPosition),
        onPanUpdate: (d) => upd(d.localPosition),
        child: SizedBox(
          height: 30,
          child: Stack(alignment: Alignment.centerLeft, clipBehavior: Clip.none, children: [
            Positioned.fill(top: 7, bottom: 7, child: ClipRRect(borderRadius: BorderRadius.circular(99), child: track)),
            Positioned(left: pos * b.maxWidth - 13, child: Container(width: 26, height: 26, decoration: BoxDecoration(shape: BoxShape.circle, color: thumb, border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)]))),
          ]),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cur = hsv.toColor();
    final pure = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: GlassCard(
        child: Column(children: [
          LayoutBuilder(builder: (c, b) {
            final h = b.maxWidth * .8;
            void upd(Offset o) => _set(hsv.withSaturation((o.dx / b.maxWidth).clamp(0.0, 1.0)).withValue((1 - o.dy / h).clamp(0.0, 1.0)));
            return GestureDetector(
              onPanDown: (d) => upd(d.localPosition),
              onPanUpdate: (d) => upd(d.localPosition),
              child: SizedBox(
                height: h,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: pure),
                        child: DecoratedBox(
                          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.white, Color(0x00FFFFFF)])),
                          child: DecoratedBox(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Colors.black]))),
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: hsv.saturation * b.maxWidth - 13, top: (1 - hsv.value) * h - 13, child: Container(width: 26, height: 26, decoration: BoxDecoration(shape: BoxShape.circle, color: cur.withOpacity(1), border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)]))),
                ]),
              ),
            );
          }),
          const SizedBox(height: 14),
          _bar(
            track: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFF0000), Color(0xFFFFFF00), Color(0xFF00FF00), Color(0xFF00FFFF), Color(0xFF0000FF), Color(0xFFFF00FF), Color(0xFFFF0000)]))),
            pos: hsv.hue / 360,
            onPos: (p) => _set(hsv.withHue(p * 359.9)),
            thumb: pure,
          ),
          _bar(
            track: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _Checker())),
              Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [cur.withOpacity(0), cur.withOpacity(1)])))),
            ]),
            pos: hsv.alpha,
            onPos: (p) => _set(hsv.withAlpha((p * 100).round() / 100)),
            thumb: cur,
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: hex,
                maxLength: 6,
                style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                decoration: const InputDecoration(counterText: '', prefixText: '#', suffixIcon: Icon(Icons.palette_outlined, color: SN.mute)),
                onChanged: (v) {
                  if (v.length == 6) {
                    final n = int.tryParse(v, radix: 16);
                    if (n != null) _set(HSVColor.fromColor(Color(0xFF000000 | n)).withAlpha(hsv.alpha));
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: TextField(
                controller: bri,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontWeight: FontWeight.w800),
                decoration: const InputDecoration(suffixIcon: Icon(Icons.wb_sunny_outlined, color: SN.mute)),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  if (n != null) _set(hsv.withValue((n.clamp(0, 100)) / 100));
                },
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (final p in presets)
                  GestureDetector(
                    onTap: () {
                      old = cur;
                      _set(HSVColor.fromColor(Color(p)));
                    },
                    child: Container(width: 38, height: 38, decoration: BoxDecoration(shape: BoxShape.circle, color: Color(p), border: Border.all(color: (cur.value & 0xFFFFFF) == (p & 0xFFFFFF) ? Colors.white : Colors.white24, width: 2))),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(width: 64, height: 96, child: Column(children: [Expanded(child: ColoredBox(color: cur, child: const SizedBox.expand())), Expanded(child: ColoredBox(color: old, child: const SizedBox.expand()))])),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _Checker extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = const Color(0xFFD4D4D8), b = Paint()..color = const Color(0xFF71717A);
    const s = 8.0;
    for (var y = 0; y * s < size.height; y++) {
      for (var x = 0; x * s < size.width; x++) {
        canvas.drawRect(Rect.fromLTWH(x * s, y * s, s, s), (x + y) % 2 == 0 ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
