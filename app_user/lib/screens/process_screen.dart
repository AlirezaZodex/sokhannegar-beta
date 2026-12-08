import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:sn_core/sn_core.dart';
import '../core/app_state.dart';
import '../core/media.dart';
import '../core/models.dart';
import 'studio_screen.dart';

class ProcessScreen extends StatefulWidget {
  final AssetEntity asset;
  const ProcessScreen({super.key, required this.asset});
  @override
  State<ProcessScreen> createState() => _P();
}

class _P extends State<ProcessScreen> {
  final pipe = Pipeline();
  int step = 0;
  double prog = 0;
  String? error;
  String? audio;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      error = null;
      step = 0;
      prog = 0;
    });
    try {
      final file = await widget.asset.originFile;
      if (file == null) throw Exception('Cannot read video');
      audio = await pipe.extractAudio(file);
      if (!mounted) return;
      setState(() => step = 1);
      await pipe.upload(audio!, widget.asset.duration.toDouble(), (p) => mounted ? setState(() => prog = p) : null);
      await _cleanAudio();
      if (!mounted) return;
      setState(() {
        step = 2;
        prog = 0;
      });
      final segs = await pipe.waitForResult((p) => mounted ? setState(() => prog = p / 100) : null);
      final app = AppState.I;
      final p = Project(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: widget.asset.title ?? 'Video',
        assetId: widget.asset.id,
        duration: widget.asset.duration.toDouble(),
        segs: segs,
        style: SubStyle(),
        created: DateTime.now(),
      );
      await app.store.upsert(p);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => StudioScreen(project: p, asset: widget.asset)));
    } on NoAudioError {
      if (mounted) setState(() => error = Tr.t('ویدیو بدون صدا است'));
    } catch (e) {
      if (mounted && !pipe.cancelled) setState(() => error = AppState.I.friendlyError(e));
    } finally {
      await _cleanAudio();
    }
  }

  Future<void> _cleanAudio() async {
    if (audio != null) {
      try {
        await File(audio!).delete();
      } catch (_) {}
      audio = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = [Tr.t('استخراج صدا'), Tr.t('ارسال صدا'), Tr.t('تشخیص گفتار')];
    return Scaffold(
      body: SnBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (error == null) SizedBox(width: 120, height: 120, child: Stack(alignment: Alignment.center, children: [CircularProgressIndicator(value: step == 0 ? null : prog.clamp(0.0, 1.0), strokeWidth: 7, color: SN.violet, backgroundColor: Colors.white12), Text(step == 0 ? '' : Tr.digits('${(prog * 100).round()}%'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))])),
              if (error != null) const Icon(Icons.error_outline, size: 72, color: SN.bad),
              const SizedBox(height: 26),
              if (error != null) Text(error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
              if (error == null)
                GlassCard(
                  child: Column(children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(children: [
                          Icon(i < step ? Icons.check_circle : (i == step ? Icons.autorenew : Icons.radio_button_unchecked), color: i < step ? SN.ok : (i == step ? SN.violet : SN.mute)),
                          const SizedBox(width: 12),
                          Text(labels[i], style: TextStyle(color: i <= step ? Colors.white : SN.mute, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
              const SizedBox(height: 16),
              Text(Tr.t('ویدیو در سرور ذخیره نمی‌شود؛ فقط صدا برای تبدیل به متن ارسال و بلافاصله حذف می‌شود.'), textAlign: TextAlign.center, style: const TextStyle(color: SN.mute, fontSize: 12.5, height: 1.8)),
              const SizedBox(height: 22),
              if (error != null) GradientButton(label: Tr.t('تلاش مجدد'), onTap: _run),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  await pipe.cancel();
                  if (mounted) Navigator.of(context).pop();
                },
                child: Text(Tr.t(error == null ? 'لغو' : 'بازگشت'), style: const TextStyle(color: SN.mute)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
