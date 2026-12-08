import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import '../core/app_state.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _L();
}

class _L extends State<LoginScreen> {
  bool register = false, busy = false;
  final name = TextEditingController(), email = TextEditingController(), pass = TextEditingController();

  Future<void> submit() async {
    if (email.text.trim().isEmpty || pass.text.length < (register ? 8 : 1) || (register && name.text.trim().isEmpty)) {
      toast(context, Tr.t(register ? 'نام، ایمیل و رمز (حداقل ۸ نویسه) را وارد کنید' : 'ایمیل و رمز را وارد کنید'));
      return;
    }
    setState(() => busy = true);
    try {
      await AppState.I.authenticate(register ? '/api/auth/register' : '/api/auth/login', {
        'email': email.text.trim(),
        'password': pass.text,
        if (register) 'name': name.text.trim(),
        'device': 'android',
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } catch (e) {
      if (mounted) toast(context, AppState.I.friendlyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SnBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ClipRRect(borderRadius: BorderRadius.circular(32), child: Image.asset('assets/logo.png', width: 120, height: 120)),
                const SizedBox(height: 14),
                const Brand(size: 26),
                const SizedBox(height: 22),
                GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    if (register) ...[TextField(controller: name, decoration: InputDecoration(hintText: Tr.t('نام'))), const SizedBox(height: 12)],
                    TextField(controller: email, keyboardType: TextInputType.emailAddress, textDirection: TextDirection.ltr, decoration: InputDecoration(hintText: Tr.t('ایمیل'))),
                    const SizedBox(height: 12),
                    TextField(controller: pass, obscureText: true, textDirection: TextDirection.ltr, decoration: InputDecoration(hintText: Tr.t('رمز عبور'))),
                    const SizedBox(height: 18),
                    GradientButton(label: Tr.t(register ? 'ثبت‌نام' : 'ورود'), busy: busy, onTap: submit),
                    const SizedBox(height: 8),
                    TextButton(onPressed: () => setState(() => register = !register), child: Text(Tr.t(register ? 'حساب دارید؟ ورود' : 'حساب ندارید؟ ثبت‌نام'), style: const TextStyle(color: SN.mute))),
                  ]),
                ),
                const SizedBox(height: 12),
                const BetaBadge(),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
