/// Subtitle presets. The same data drives the live preview (overlay.dart) and the FFmpeg/ASS export (ass_builder.dart).
class Fx {
  final String id;
  final String fa;
  final String anim; // none | fade | pop | zoom | slide | kf (karaoke sweep) | hl (word highlight) | type
  final int color;
  final int? hi, stroke, glow, box, shadowC;
  final double sw, shadow;
  final bool pop, hollow;
  const Fx(this.id, this.fa, this.anim, this.color, {this.hi, this.stroke = 0xFF000000, this.glow, this.box, this.shadowC, this.sw = 3, this.shadow = 1, this.pop = false, this.hollow = false});
}

const List<Fx> kFx = [
  Fx('classic', 'ساده', 'none', 0xFFFFFFFF),
  Fx('hormozi', 'هرمزی', 'hl', 0xFFFFFFFF, hi: 0xFFFACC15, sw: 5, shadow: 0, pop: true),
  Fx('karaoke', 'کاراوکه', 'kf', 0xFFFFFFFF, hi: 0xFFA855F7),
  Fx('type', 'ماشین‌تحریر', 'type', 0xFFFFFFFF),
  Fx('neonv', 'نئون بنفش', 'fade', 0xFFF5D0FE, stroke: 0xFFA855F7, sw: 2, shadow: 0, glow: 0xFFA855F7),
  Fx('neonb', 'نئون آبی', 'fade', 0xFFDBEAFE, stroke: 0xFF3B82F6, sw: 2, shadow: 0, glow: 0xFF3B82F6),
  Fx('gold', 'طلایی', 'none', 0xFFFCD34D, stroke: 0xFF92400E, shadow: 2),
  Fx('box', 'جعبه‌ای', 'pop', 0xFF111111, box: 0xFFFDE047, sw: 0, shadow: 0),
  Fx('comic', 'کامیکس', 'pop', 0xFFFFFFFF, sw: 6, shadow: 5, shadowC: 0xFFEC4899),
  Fx('pop', 'پاپ', 'pop', 0xFFFFFFFF),
  Fx('slide', 'اسلاید', 'slide', 0xFFFFFFFF),
  Fx('fade', 'محو', 'fade', 0xFFFFFFFF),
  Fx('zoom', 'زوم', 'zoom', 0xFFFFFFFF, sw: 4, shadow: 0),
  Fx('outline', 'توخالی', 'none', 0xFFFFFFFF, stroke: 0xFFFFFFFF, sw: 2, shadow: 0, hollow: true),
  Fx('retro', 'ریترو', 'none', 0xFFFDE68A, stroke: 0xFF9D174D, shadow: 6, shadowC: 0xFFDB2777),
  Fx('marker', 'ماژیک', 'pop', 0xFF111111, box: 0xFFFDE047, sw: 0, shadow: 0),
];

Fx fxOf(String id) => kFx.firstWhere((e) => e.id == id, orElse: () => kFx.first);
