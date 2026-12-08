import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:sn_core/sn_core.dart';
import 'package:video_player/video_player.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../render/effects.dart';
import '../render/font_manager.dart';
import '../widgets/color_picker.dart';
import '../widgets/overlay.dart';

class StudioScreen extends StatefulWidget {
  final Project project;
  final AssetEntity asset;
  const StudioScreen({super.key, required this.project, required this.asset});
  @override
  State<StudioScreen> createState() => _St();
}

class _St extends State<StudioScreen> {
  late Project p = widget.project;
  VideoPlayerController? vc;
  File? src;
  final pos = ValueNotifier<double>(0);
  int tab = 0;
  final List<String> undo = [], redo = [];
  DateTime lastSnap = DateTime(2000);
  Timer? saveT;
  String? loadError;
  int colorEpoch = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      src = await widget.asset.originFile;
      if (src == null) throw Exception('missing');
      final c = VideoPlayerController.file(src!);
      await c.initialize();
      c.addListener(() {
        pos.value = c.value.position.inMilliseconds / 1000;
        if (mounted && c.value.isPlaying != _playing) setState(() => _playing = c.value.isPlaying);
      });
      if (!mounted) return;
      setState(() => vc = c);
    } catch (_) {
      if (mounted) setState(() => loadError = Tr.t('ویدیوی اصلی در گالری پیدا نشد؛ ویرایش ممکن نیست.'));
    }
  }

  bool _playing = false;

  @override
  void dispose() {
    saveT?.cancel();
    AppState.I.store.upsert(p);
    vc?.dispose();
    super.dispose();
  }

  // ---- editing helpers
  void _snap({bool typing = false}) {
    final now = DateTime.now();
    if (typing && now.difference(lastSnap).inMilliseconds < 1500) return;
    lastSnap = now;
    undo.add(jsonEncode(p.segs.map((e) => e.toJson()).toList()));
    if (undo.length > 50) undo.removeAt(0);
    redo.clear();
  }

  void _restore(String j) => p.segs = (jsonDecode(j) as List).map((e) => Seg.fromJson(e)).toList();
  void _undo() {
    if (undo.isEmpty) return;
    redo.add(jsonEncode(p.segs.map((e) => e.toJson()).toList()));
    _restore(undo.removeLast());
    _changed();
  }

  void _redo() {
    if (redo.isEmpty) return;
    undo.add(jsonEncode(p.segs.map((e) => e.toJson()).toList()));
    _restore(redo.removeLast());
    _changed();
  }

  void _changed() {
    setState(() {});
    saveT?.cancel();
    saveT = Timer(const Duration(milliseconds: 600), () => AppState.I.store.upsert(p));
  }

  Seg? _current(double t) {
    for (final s in p.segs) {
      if (t >= s.start && t < s.end) return s;
    }
    return null;
  }

  void _replay() {
    final s = _current(pos.value) ?? (p.segs.isEmpty ? null : p.segs.first);
    if (s == null || vc == null) return;
    vc!.seekTo(Duration(milliseconds: (s.start * 1000).round()));
    vc!.play();
  }

  String _fmt(double s) => Tr.digits('${s ~/ 60}:${(s % 60).floor().toString().padLeft(2, '0')}');

  // ---- build
  @override
  Widget build(BuildContext context) {
    if (loadError != null) return Scaffold(appBar: SnAppBar(p.title), body: SnBackground(child: Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(loadError!, textAlign: TextAlign.center)))));
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SnBackground(
        child: SafeArea(
          child: vc == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Row(children: [
                      IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20), onPressed: () => Navigator.of(context).pop()),
                      Expanded(child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                      IconButton(icon: Icon(Icons.undo_rounded, color: undo.isEmpty ? SN.mute : Colors.white), onPressed: _undo),
                      IconButton(icon: Icon(Icons.redo_rounded, color: redo.isEmpty ? SN.mute : Colors.white), onPressed: _redo),
                      GestureDetector(onTap: _exportSheet, child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), decoration: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(14)), child: Text(Tr.t('خروجی'), style: const TextStyle(fontWeight: FontWeight.w800)))),
                    ]),
                  ),
                  Expanded(flex: 5, child: Center(child: _video())),
                  _controls(),
                  _tabs(),
                  Expanded(flex: 6, child: AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: KeyedSubtree(key: ValueKey(tab), child: [_textTab, _fontTab, _colorTab, _fxTab, _layoutTab][tab]()))),
                ]),
        ),
      ),
    );
  }

  Widget _video() {
    final c = vc!;
    return AspectRatio(
      aspectRatio: c.value.aspectRatio,
      child: LayoutBuilder(builder: (ctx, b) {
        final box = Size(b.maxWidth, b.maxHeight);
        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: GestureDetector(
            onPanUpdate: (d) {
              p.style.px = (p.style.px + d.delta.dx / box.width * 100).clamp(5.0, 95.0);
              p.style.py = (p.style.py + d.delta.dy / box.height * 100).clamp(5.0, 95.0);
              _changed();
            },
            onTap: () => c.value.isPlaying ? c.pause() : c.play(),
            child: Stack(children: [
              Positioned.fill(child: VideoPlayer(c)),
              ValueListenableBuilder<double>(
                valueListenable: pos,
                builder: (_, t, __) {
                  final s = _current(t);
                  return s == null ? const SizedBox.shrink() : Stack(children: [SubtitleOverlay(seg: s, t: t, st: p.style, box: box)]);
                },
              ),
            ]),
          ),
        );
      }),
    );
  }

  Widget _controls() {
    final c = vc!;
    final dur = c.value.duration.inMilliseconds / 1000;
    return ValueListenableBuilder<double>(
      valueListenable: pos,
      builder: (_, t, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          GestureDetector(onTap: () => _playing ? c.pause() : c.play(), child: Container(width: 44, height: 44, decoration: const BoxDecoration(gradient: SN.grad, shape: BoxShape.circle), child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded))),
          Expanded(child: Slider(value: t.clamp(0.0, dur > 0 ? dur : 1.0), max: dur > 0 ? dur : 1.0, activeColor: SN.violet, inactiveColor: Colors.white12, onChanged: (v) => c.seekTo(Duration(milliseconds: (v * 1000).round())))),
          Text('${_fmt(t)} / ${_fmt(dur)}', style: const TextStyle(fontSize: 11.5, color: SN.mute)),
        ]),
      ),
    );
  }

  Widget _tabs() {
    final names = ['متن', 'فونت', 'رنگ', 'افکت', 'چیدمان'];
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => tab = i),
              child: AnimatedContainer(duration: const Duration(milliseconds: 200), padding: const EdgeInsets.symmetric(vertical: 9), decoration: BoxDecoration(gradient: tab == i ? SN.grad : null, borderRadius: BorderRadius.circular(12)), child: Center(child: Text(Tr.t(names[i]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: tab == i ? Colors.white : SN.mute)))),
            ),
          ),
      ]),
    );
  }

  // ---- text tab
  Widget _textTab() {
    final t = pos.value;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
      for (var i = 0; i < p.segs.length; i++) _segRow(i, t),
      const SizedBox(height: 8),
      GradientButton(
        label: Tr.t('افزودن جمله'),
        icon: Icons.add,
        onTap: () {
          _snap();
          final d = vc!.value.duration.inMilliseconds / 1000;
          final s = t.clamp(0.0, d);
          p.segs.add(Seg(s, (s + 2).clamp(0.0, d), Tr.t('متن'), 'fa'));
          p.segs.sort((a, b) => a.start.compareTo(b.start));
          _changed();
        },
      ),
    ]);
  }

  Widget _num(double v, ValueChanged<double> on) => SizedBox(
        width: 62,
        child: TextFormField(
          key: ValueKey(v.toStringAsFixed(2)),
          initialValue: v.toStringAsFixed(1),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(vertical: 8), isDense: true),
          onFieldSubmitted: (s) {
            final n = double.tryParse(s);
            if (n != null) on(n);
          },
        ),
      );

  Widget _segRow(int i, double t) {
    final s = p.segs[i];
    final active = t >= s.start && t < s.end;
    return Padding(
      key: ValueKey(identityHashCode(s)),
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        border: active ? SN.violet : null,
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            GestureDetector(onTap: () => vc!.seekTo(Duration(milliseconds: (s.start * 1000).round())), child: const Icon(Icons.play_circle_outline, color: SN.pink)),
            const SizedBox(width: 8),
            _num(s.start, (v) {
              _snap();
              s.start = v.clamp(0.0, s.end - .1);
              _changed();
            }),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('→')),
            _num(s.end, (v) {
              _snap();
              s.end = v.clamp(s.start + .1, vc!.value.duration.inMilliseconds / 1000);
              _changed();
            }),
            const Spacer(),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: (s.lang == 'fa' ? SN.violet : SN.blue).withOpacity(.25), borderRadius: BorderRadius.circular(8)), child: Text(s.lang.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800))),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: SN.mute),
              color: const Color(0xFF1A1330),
              onSelected: (v) {
                _snap();
                if (v == 'del') p.segs.removeAt(i);
                if (v == 'merge' && i + 1 < p.segs.length) {
                  s.text = '${s.text} ${p.segs[i + 1].text}';
                  s.end = p.segs[i + 1].end;
                  s.lang = detectLang(s.text);
                  p.segs.removeAt(i + 1);
                }
                if (v == 'split') {
                  final cut = (t > s.start + .2 && t < s.end - .2) ? t : (s.start + s.end) / 2;
                  final w = s.text.split(' ');
                  final k = (w.length * (cut - s.start) / (s.end - s.start)).round().clamp(1, w.length > 1 ? w.length - 1 : 1);
                  final a = w.take(k).join(' '), b = w.skip(k).join(' ');
                  final end0 = s.end;
                  s.text = a;
                  s.end = cut;
                  p.segs.insert(i + 1, Seg(cut, end0, b.isEmpty ? a : b, detectLang(b.isEmpty ? a : b)));
                }
                _changed();
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'split', child: Text(Tr.t('تقسیم'))),
                if (i + 1 < p.segs.length) PopupMenuItem(value: 'merge', child: Text(Tr.t('ادغام با بعدی'))),
                PopupMenuItem(value: 'del', child: Text(Tr.t('حذف'), style: const TextStyle(color: SN.bad))),
              ],
            ),
          ]),
          const SizedBox(height: 6),
          TextFormField(
            initialValue: s.text,
            minLines: 1,
            maxLines: 4,
            textDirection: s.lang == 'fa' ? TextDirection.rtl : TextDirection.ltr,
            onChanged: (v) {
              _snap(typing: true);
              s.text = v;
              s.lang = detectLang(v);
              saveT?.cancel();
              saveT = Timer(const Duration(milliseconds: 600), () => AppState.I.store.upsert(p));
              setState(() {});
            },
          ),
        ]),
      ),
    );
  }

  // ---- font tab
  Widget _fontTab() {
    final fonts = <List<Object>>[...kFonts, for (final k in FontManager.custom.keys) [k, k, true, '', '']];
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
      Text('${Tr.t('اندازه')}: ${Tr.digits(p.style.sizePct.toStringAsFixed(1))}%', style: const TextStyle(color: SN.mute, fontSize: 12.5)),
      Slider(value: p.style.sizePct, min: 2.5, max: 10, activeColor: SN.violet, onChanged: (v) {
        p.style.sizePct = v;
        _changed();
      }),
      for (final f in fonts)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassCard(
            onTap: () {
              p.style.font = f[0] as String;
              _changed();
            },
            border: p.style.font == f[0] ? SN.violet : null,
            child: Row(children: [
              Expanded(child: Text((f[2] as bool) ? 'زیرنویس فارسی  Aa' : 'Subtitle Aa', style: TextStyle(fontFamily: f[0] as String, fontSize: 22))),
              Text(f[1] as String, style: const TextStyle(color: SN.mute, fontSize: 12)),
            ]),
          ),
        ),
      const SizedBox(height: 6),
      GradientButton(
        label: Tr.t('افزودن فونت'),
        icon: Icons.upload_file,
        onTap: () async {
          final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['ttf', 'otf']);
          final path = r?.files.single.path;
          if (path == null) return;
          final fam = await FontManager.importFont(path);
          if (fam == null) {
            if (mounted) toast(context, 'Unsupported font file');
            return;
          }
          p.style.font = fam;
          _changed();
        },
      ),
    ]);
  }

  // ---- colour tab
  Widget _colorTab() {
    final cur = p.style.colorOrNull ?? Color(fxOf(p.style.effect).color);
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
      ColorPickerPanel(key: ValueKey(colorEpoch), initial: cur, onChanged: (c) {
        p.style.color = c.value;
        _changed();
      }),
      const SizedBox(height: 10),
      TextButton(onPressed: () {
        p.style.color = null;
        colorEpoch++;
        _changed();
      }, child: Text('${Tr.t('افکت')} ↺', style: const TextStyle(color: SN.mute))),
    ]);
  }

  // ---- effects tab
  Widget _fxTab() {
    return GridView.count(
      crossAxisCount: 3,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: .95,
      children: [
        for (final e in kFx)
          GestureDetector(
            onTap: () {
              p.style.effect = e.id;
              p.style.color = null;
              colorEpoch++;
              _changed();
              _replay();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: p.style.effect == e.id ? SN.violet.withOpacity(.22) : Colors.black26, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.style.effect == e.id ? SN.violet : SN.line)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [FxSample(e.id, p.style), Text(Tr.t(e.fa), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))]),
            ),
          ),
      ],
    );
  }

  // ---- layout tab
  Widget _layoutTab() {
    Widget row(String label, String val, double v, double min, double max, ValueChanged<double> on) => GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Column(children: [Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(Tr.t(label)), Text(val, style: const TextStyle(color: SN.mute))]), Slider(value: v.clamp(min, max), min: min, max: max, activeColor: SN.violet, onChanged: (x) {
            on(x);
            _changed();
          })]),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
      row('سرعت افکت', Tr.digits('${p.style.speed.toStringAsFixed(1)}×'), p.style.speed, .5, 2.5, (v) => p.style.speed = v),
      const SizedBox(height: 8),
      row('موقعیت افقی', Tr.digits('${p.style.px.round()}%'), p.style.px, 5, 95, (v) => p.style.px = v),
      const SizedBox(height: 8),
      row('موقعیت عمودی', Tr.digits('${p.style.py.round()}%'), p.style.py, 5, 95, (v) => p.style.py = v),
      const SizedBox(height: 8),
      row('چرخش', Tr.digits('${p.style.rot.round()}°'), p.style.rot, -30, 30, (v) => p.style.rot = v),
      const SizedBox(height: 12),
      GradientButton(label: Tr.t('بازنشانی چیدمان'), onTap: () {
        p.style.px = 50;
        p.style.py = 78;
        p.style.rot = 0;
        p.style.speed = 1;
        _changed();
      }),
    ]);
  }

  // ---- export
  void _exportSheet() {
    int q = 720, fps = 30;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF120D24),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Tr.t('خروجی'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            Text(Tr.t('کیفیت'), style: const TextStyle(color: SN.mute)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [for (final v in [720, 1080]) SnChip('${v}p', on: q == v, onTap: () => set(() => q = v))]),
            const SizedBox(height: 14),
            const Text('FPS', style: TextStyle(color: SN.mute)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [for (final v in [24, 30, 60]) SnChip('$v', on: fps == v, onTap: () => set(() => fps = v))]),
            const SizedBox(height: 20),
            GradientButton(label: Tr.t('شروع خروجی'), onTap: () {
              Navigator.pop(ctx);
              _runExport(q, fps);
            }),
          ]),
        ),
      ),
    );
  }

  Future<void> _runExport(int q, int fps) async {
    final progress = ValueNotifier<double>(0);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF120D24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: SN.line)),
        title: Text(Tr.t('در حال ساخت ویدیو…')),
        content: ValueListenableBuilder<double>(valueListenable: progress, builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [LinearProgressIndicator(value: v, color: SN.violet, backgroundColor: Colors.white12), const SizedBox(height: 8), Text(Tr.digits('${(v * 100).round()}%'))])),
        actions: [TextButton(onPressed: Exporter.cancel, child: Text(Tr.t('لغو')))],
      ),
    );
    final r = await Exporter.run(p, src!, vc!.value.size, q, fps, (v) => progress.value = v);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (r.assetId != null) {
      p.exportAssetId = r.assetId;
      await AppState.I.store.upsert(p);
      if (mounted) toast(context, Tr.t('ویدیو در گالری ذخیره شد'));
    } else if (r.error != null && r.error != 'busy') {
      toast(context, '${Tr.t('خروجی ناموفق بود')} (${r.error})');
    }
  }
}
