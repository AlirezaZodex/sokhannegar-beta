import 'dart:ui';
import 'package:flutter/material.dart';
import 'theme.dart';

/// Dark page with soft aurora blobs (same look as the design prototype).
class SnBackground extends StatelessWidget {
  final Widget child;
  const SnBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(child: ColoredBox(color: SN.bg)),
      Positioned(top: -90, right: -70, child: _blob(320, const Color(0xFF7C3AED), .5)),
      Positioned(top: 260, left: -130, child: _blob(300, const Color(0xFF2563EB), .38)),
      Positioned(bottom: -70, right: -50, child: _blob(260, const Color(0xFFC026D3), .28)),
      Positioned.fill(child: child),
    ]);
  }

  Widget _blob(double s, Color c, double o) => IgnorePointer(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
          child: Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: c.withOpacity(o))),
        ),
      );
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? border;
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.border});
  @override
  Widget build(BuildContext context) {
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(color: SN.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: border ?? SN.line)),
          child: child,
        ),
      ),
    );
    return onTap == null ? box : GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: box);
  }
}

class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final IconData? icon;
  const GradientButton({super.key, required this.label, this.onTap, this.busy = false, this.icon});
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return Opacity(
      opacity: enabled ? 1 : .55,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: SN.grad,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: const Color(0xFF7846FF).withOpacity(.45), blurRadius: 26, offset: const Offset(0, 10))],
          ),
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: 20, color: Colors.white), const SizedBox(width: 8)],
                  Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                ]),
        ),
      ),
    );
  }
}

class SnChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const SnChip(this.label, {super.key, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? SN.violet.withOpacity(.25) : SN.card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? SN.violet : SN.line),
          ),
          child: Text(label, style: TextStyle(color: on ? Colors.white : SN.mute, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ),
      );
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip(this.label, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
        decoration: BoxDecoration(color: color.withOpacity(.16), borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

class SnAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget> actions;
  const SnAppBar(this.title, {super.key, this.actions = const []});
  @override
  Size get preferredSize => const Size.fromHeight(60);
  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: actions,
      );
}

class Brand extends StatelessWidget {
  final double size;
  const Brand({super.key, this.size = 20});
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFE9D5FF), SN.violet, Color(0xFF60A5FA)]).createShader(r),
        child: Text('SokhanNegar', style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -.2)),
      );
}

class BetaBadge extends StatelessWidget {
  const BetaBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: SN.warn.withOpacity(.16), borderRadius: BorderRadius.circular(8), border: Border.all(color: SN.warn.withOpacity(.5))),
        child: const Text('BETA', style: TextStyle(color: SN.warn, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: .6)),
      );
}
