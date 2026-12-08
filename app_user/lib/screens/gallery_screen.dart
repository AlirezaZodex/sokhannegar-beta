import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:sn_core/sn_core.dart';
import '../core/config.dart';
import 'process_screen.dart';

/// Reads videos straight from the phone gallery (nothing is copied or uploaded here).
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});
  @override
  State<GalleryScreen> createState() => _G();
}

class _G extends State<GalleryScreen> {
  List<AssetEntity> items = [];
  bool loading = true, denied = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) {
      setState(() {
        denied = true;
        loading = false;
      });
      return;
    }
    final paths = await PhotoManager.getAssetPathList(type: RequestType.video, onlyAll: true);
    final list = paths.isEmpty ? <AssetEntity>[] : await paths.first.getAssetListPaged(page: 0, size: 300);
    setState(() {
      items = list;
      loading = false;
    });
  }

  String fmt(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  void pick(AssetEntity a) {
    if (a.duration > kMaxVideoSeconds) {
      toast(context, Tr.t('مدت ویدیو نباید بیشتر از ۱۰ دقیقه باشد.'));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ProcessScreen(asset: a)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SnAppBar(Tr.t('انتخاب ویدیو')),
      body: SnBackground(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : denied
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(Tr.t('دسترسی به گالری داده نشد')), const SizedBox(height: 12), TextButton(onPressed: PhotoManager.openSetting, child: const Text('Settings'))]))
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 100, 10, 20),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: 6),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final a = items[i];
                      final tooLong = a.duration > kMaxVideoSeconds;
                      return GestureDetector(
                        onTap: () => pick(a),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(fit: StackFit.expand, children: [
                            FutureBuilder<Uint8List?>(future: a.thumbnailDataWithSize(const ThumbnailSize(260, 260)), builder: (_, s) => s.data == null ? const ColoredBox(color: Color(0xFF1A1330)) : Image.memory(s.data!, fit: BoxFit.cover)),
                            if (tooLong) Container(color: Colors.black54, child: const Icon(Icons.lock_outline, color: Colors.white70)),
                            Positioned(bottom: 6, left: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)), child: Text(fmt(a.duration), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)))),
                          ]),
                        ),
                      );
                    },
                  ),
      ),
      extendBodyBehindAppBar: true,
    );
  }
}
