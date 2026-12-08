import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import '../core/media.dart';
import 'login_screen.dart';
import 'update_dialog.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> pickAvatar(BuildContext context) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = r?.files.single.path;
    if (path != null) await AppState.I.setAvatar(path);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.I;
    return AnimatedBuilder(
      animation: Listenable.merge([app, Tr.lang]),
      builder: (_, __) => ListView(padding: const EdgeInsets.fromLTRB(18, 20, 18, 120), children: [
        Center(
          child: GestureDetector(
            onTap: () => pickAvatar(context),
            child: Stack(children: [
              Container(
                width: 118,
                height: 118,
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [SN.violet, SN.blue, SN.pink, SN.violet]), boxShadow: [BoxShadow(color: Color(0x99A855F7), blurRadius: 40)]),
                child: ClipOval(child: Container(color: const Color(0xFF1A1530), child: app.avatarPath != null ? Image.file(File(app.avatarPath!), fit: BoxFit.cover, width: 110, height: 110) : Center(child: Text(app.name.isEmpty ? '?' : app.name.characters.first, style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900))))),
              ),
              Positioned(bottom: 0, right: 0, child: Container(width: 36, height: 36, decoration: BoxDecoration(gradient: SN.grad, shape: BoxShape.circle, border: Border.all(color: SN.bg, width: 3)), child: const Icon(Icons.camera_alt_rounded, size: 17, color: Colors.white))),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Center(child: Text(app.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
        Center(child: Text(app.email, style: const TextStyle(color: SN.mute))),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('v$kVersionName', style: const TextStyle(color: SN.mute)), const SizedBox(width: 8), const BetaBadge()]),
        const SizedBox(height: 18),
        GlassCard(
          child: Row(children: [
            Container(width: 76, height: 76, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [SN.violet, SN.blue, SN.pink, SN.violet])), child: Container(margin: const EdgeInsets.all(5), decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF150F2A)), child: Center(child: Text(Tr.digits('10'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900))))),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(Tr.t('استفادهٔ رایگان'), style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(Tr.t('هر ویدیو حداکثر ۱۰ دقیقه. تعداد پروژه‌ها نامحدود است.'), style: const TextStyle(color: SN.mute, fontSize: 12.5, height: 1.7))])),
          ]),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.language, color: SN.pink),
              title: Text(Tr.t('زبان برنامه')),
              trailing: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: 'fa', label: Text('فارسی')), ButtonSegment(value: 'en', label: Text('EN'))],
                selected: {Tr.lang.value},
                onSelectionChanged: (s) => app.setLang(s.first),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.system_update_alt, color: SN.pink),
              title: Text(Tr.t('به‌روزرسانی برنامه')),
              subtitle: Text('v$kVersionName'),
              onTap: () async {
                final u = await UpdateService.check();
                if (!context.mounted) return;
                if (u != null && u.available) {
                  showUpdateDialog(context, u);
                } else {
                  toast(context, Tr.t('نسخهٔ شما به‌روز است'));
                }
              },
            ),
            ListTile(leading: const Icon(Icons.info_outline, color: SN.pink), title: Text(Tr.t('دربارهٔ برنامه')), onTap: () => _about(context)),
            ListTile(
              leading: const Icon(Icons.logout, color: SN.bad),
              title: Text(Tr.t('خروج از حساب'), style: const TextStyle(color: SN.bad)),
              onTap: () async {
                await app.signOut();
                if (context.mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
              },
            ),
          ]),
        ),
      ]),
    );
  }

  void _about(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF120D24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: SN.line)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(borderRadius: BorderRadius.circular(26), child: Image.asset('assets/logo.png', width: 110)),
          const SizedBox(height: 12),
          const Brand(size: 22),
          const SizedBox(height: 6),
          Row(mainAxisSize: MainAxisSize.min, children: [Text('v$kVersionName ($kVersionCode)', style: const TextStyle(color: SN.mute)), const SizedBox(width: 8), const BetaBadge()]),
          const SizedBox(height: 12),
          Text(Tr.t('ویدیو در سرور ذخیره نمی‌شود؛ فقط صدا برای تبدیل به متن ارسال و بلافاصله حذف می‌شود.'), textAlign: TextAlign.center, style: const TextStyle(color: SN.mute, fontSize: 12.5, height: 1.8)),
        ]),
      ),
    );
  }
}
