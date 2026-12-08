import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';
import 'package:sn_core/sn_core.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import '../core/media.dart';
import '../core/models.dart';
import 'gallery_screen.dart';
import 'profile_screen.dart';
import 'studio_screen.dart';
import 'support_screen.dart';
import 'update_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _H();
}

class _H extends State<HomeScreen> {
  int tab = 0;
  final app = AppState.I;

  @override
  void initState() {
    super.initState();
    app.loadAd();
    app.api.onSignedOut = () {
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    };
    WidgetsBinding.instance.addPostFrameCallback((_) => checkUpdateOnStart(context));
  }

  void newVideo() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GalleryScreen()));

  @override
  Widget build(BuildContext context) {
    final pages = [const _HomeTab(), const _ProjectsTab(), const SupportScreen(), const ProfileScreen()];
    final idx = tab < 2 ? tab : tab; // 0 home, 1 projects, 2 support, 3 profile
    return Scaffold(
      extendBody: true,
      body: SnBackground(child: SafeArea(bottom: false, child: IndexedStack(index: idx, children: pages))),
      bottomNavigationBar: _NavBar(tab: tab, onTab: (i) => setState(() => tab = i), onPlus: newVideo),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onPlus;
  const _NavBar({required this.tab, required this.onTab, required this.onPlus});
  @override
  Widget build(BuildContext context) {
    Widget item(int i, IconData icon, String label) => Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTab(i),
            child: AnimatedScale(
              scale: tab == i ? 1.12 : 1,
              duration: const Duration(milliseconds: 250),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, color: tab == i ? const Color(0xFFE9D5FF) : SN.mute, size: 24, shadows: tab == i ? const [Shadow(color: SN.violet, blurRadius: 12)] : null),
                const SizedBox(height: 3),
                Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: tab == i ? Colors.white : SN.mute)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, 14 + MediaQuery.of(context).padding.bottom),
      child: Container(
        height: 68,
        decoration: BoxDecoration(color: const Color(0xD9140E28), borderRadius: BorderRadius.circular(34), border: Border.all(color: SN.line), boxShadow: [BoxShadow(color: SN.violet.withOpacity(.25), blurRadius: 40), const BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 14))]),
        child: Row(children: [
          item(0, Icons.home_rounded, Tr.t('خانه')),
          item(1, Icons.folder_rounded, Tr.t('پروژه‌ها')),
          Expanded(
            child: Transform.translate(
              offset: const Offset(0, -18),
              child: GestureDetector(
                onTap: onPlus,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(22), border: Border.all(color: SN.bg, width: 3), boxShadow: [BoxShadow(color: const Color(0xFF8B3DFF).withOpacity(.65), blurRadius: 28, offset: const Offset(0, 10))]),
                  child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
          item(2, Icons.confirmation_number_rounded, Tr.t('پشتیبانی')),
          item(3, Icons.person_rounded, Tr.t('پروفایل')),
        ]),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab();
  @override
  Widget build(BuildContext context) {
    final app = AppState.I;
    return AnimatedBuilder(
      animation: app,
      builder: (_, __) => ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 120), children: [
        const AdBanner(),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(Tr.t('سلام'), style: const TextStyle(color: SN.mute, fontSize: 13)), Text(app.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))])),
          const Brand(size: 17),
        ]),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GalleryScreen())),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 34),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), border: Border.all(color: SN.violet.withOpacity(.6), width: 1.5), gradient: LinearGradient(colors: [SN.violet.withOpacity(.16), SN.blue.withOpacity(.08)])),
            child: Column(children: [
              const Icon(Icons.video_library_rounded, size: 46, color: SN.pink),
              const SizedBox(height: 10),
              Text(Tr.t('ویدیو جدید'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(Tr.t('MP4 یا MOV، حداکثر ۱۰ دقیقه'), style: const TextStyle(color: SN.mute, fontSize: 13)),
            ]),
          ),
        ),
        const SizedBox(height: 22),
        Text(Tr.t('آخرین پروژه‌ها'), style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (app.store.items.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(Tr.t('هنوز پروژه‌ای ندارید'), style: const TextStyle(color: SN.mute)))),
        for (final p in app.store.items.take(3)) ProjectTile(p),
      ]),
    );
  }
}

class AdBanner extends StatelessWidget {
  const AdBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final ad = AppState.I.ad;
    if (ad == null) {
      return GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Scaffold(body: SupportScreen(initialCategory: 'ad')))),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: SN.violet.withOpacity(.6), width: 1.5), gradient: LinearGradient(colors: [SN.violet.withOpacity(.14), SN.blue.withOpacity(.08)])),
          child: Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.campaign_rounded, color: Colors.white)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(Tr.t('محل تبلیغات شما'), style: const TextStyle(fontWeight: FontWeight.w800)), Text(Tr.t('برای ثبت تبلیغ اینجا بزنید'), style: const TextStyle(color: SN.mute, fontSize: 12))])),
            const Icon(Icons.chevron_right, color: SN.mute),
          ]),
        ),
      );
    }
    return GestureDetector(
      onTap: () async {
        final u = Uri.tryParse(ad['link'] as String? ?? '');
        if (u != null && (u.scheme == 'https' || u.scheme == 'http')) await launchUrl(u, mode: LaunchMode.externalApplication);
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(children: [
          AspectRatio(aspectRatio: 3, child: Image.network('$kApiBase${ad['image_url']}', fit: BoxFit.cover, width: double.infinity, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF1A1330)))),
          Positioned(top: 8, right: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(99)), child: Text(Tr.t('تبلیغ'), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)))),
        ]),
      ),
    );
  }
}

class _ProjectsTab extends StatelessWidget {
  const _ProjectsTab();
  @override
  Widget build(BuildContext context) {
    final app = AppState.I;
    return AnimatedBuilder(
      animation: app,
      builder: (_, __) => ListView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 120), children: [
        Text(Tr.t('پروژه‌ها'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        if (app.store.items.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(Tr.t('هنوز پروژه‌ای ندارید'), style: const TextStyle(color: SN.mute)))),
        for (final p in app.store.items) ProjectTile(p),
      ]),
    );
  }
}

class ProjectTile extends StatelessWidget {
  final Project p;
  const ProjectTile(this.p, {super.key});

  /// Rule: a project can only be edited while its source video is still in the phone gallery.
  Future<void> open(BuildContext context) async {
    final a = await AssetEntity.fromId(p.assetId);
    if (!context.mounted) return;
    if (a == null) {
      toast(context, Tr.t('ویدیوی اصلی در گالری پیدا نشد؛ ویرایش ممکن نیست.'));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudioScreen(project: p, asset: a)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        onTap: () => open(context),
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          FutureBuilder<AssetEntity?>(
            future: AssetEntity.fromId(p.assetId),
            builder: (_, s) => ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(width: 56, height: 74, child: s.data == null ? const ColoredBox(color: Color(0xFF241A40), child: Icon(Icons.link_off, color: SN.mute)) : AssetEntityImage(s.data!)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), Text(Tr.digits('${p.segs.length} • ${p.duration.round()}s'), style: const TextStyle(color: SN.mute, fontSize: 12))])),
          IconButton(icon: const Icon(Icons.delete_outline, color: SN.mute), onPressed: () async {
            await AppState.I.store.remove(p.id);
            AppState.I.notifyListeners();
          }),
        ]),
      ),
    );
  }
}
