import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import 'api.dart';
import 'pages.dart';

class AdminLogin extends StatefulWidget {
  const AdminLogin({super.key});
  @override
  State<AdminLogin> createState() => _L();
}

class _L extends State<AdminLogin> {
  final u = TextEditingController(), p = TextEditingController(), c = TextEditingController();
  bool needCode = false, busy = false;

  Future<void> go() async {
    setState(() => busy = true);
    try {
      final r = await Adm.api.post('/api/admin/login', {'username': u.text.trim(), 'password': p.text, if (c.text.isNotEmpty) 'code': c.text.trim()});
      await Adm.api.setTokens(r['access_token'], null);
      if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AdminShell()));
    } on ApiError catch (e) {
      if (e.message == 'code_required') {
        setState(() => needCode = true);
      } else if (mounted) {
        toast(context, e.message == 'network' ? 'اتصال به سرور برقرار نشد' : 'ورود ناموفق بود');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SnBackground(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ClipRRect(borderRadius: BorderRadius.circular(30), child: Image.asset('assets/logo.png', width: 110)),
                const SizedBox(height: 12),
                const Brand(size: 24),
                const SizedBox(height: 6),
                const Row(mainAxisSize: MainAxisSize.min, children: [Text('پنل مدیریت', style: TextStyle(color: SN.mute)), SizedBox(width: 8), BetaBadge()]),
                const SizedBox(height: 20),
                GlassCard(
                  child: Column(children: [
                    TextField(controller: u, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'نام کاربری')),
                    const SizedBox(height: 12),
                    TextField(controller: p, obscureText: true, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'رمز عبور')),
                    if (needCode) ...[const SizedBox(height: 12), TextField(controller: c, keyboardType: TextInputType.number, maxLength: 6, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'کد تأیید دومرحله‌ای', counterText: ''))],
                    const SizedBox(height: 16),
                    GradientButton(label: 'ورود', busy: busy, onTap: go),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}
