import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _S();
}

class _S extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    final app = AppState.I;
    final wait = Future.delayed(const Duration(milliseconds: 1400));
    final ok = app.api.signedIn ? await app.fetchMe() : false;
    await wait;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(pageBuilder: (_, __, ___) => ok ? const HomeScreen() : const LoginScreen(), transitionsBuilder: (_, a, __, w) => FadeTransition(opacity: a, child: w)));
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SnBackground(
        child: Center(
          child: FadeTransition(
            opacity: c,
            child: ScaleTransition(
              scale: CurvedAnimation(parent: c, curve: Curves.easeOutBack),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ClipRRect(borderRadius: BorderRadius.circular(40), child: Image.asset('assets/logo.png', width: 190, height: 190)),
                const SizedBox(height: 22),
                const Brand(size: 30),
                const SizedBox(height: 10),
                Row(mainAxisSize: MainAxisSize.min, children: [Text('v$kVersionName', style: const TextStyle(color: SN.mute)), const SizedBox(width: 8), const BetaBadge()]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
