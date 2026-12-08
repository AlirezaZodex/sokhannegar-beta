import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import '../core/media.dart';

Future<void> checkUpdateOnStart(BuildContext context) async {
  final u = await UpdateService.check();
  if (u != null && u.available && context.mounted) showUpdateDialog(context, u);
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo u) {
  return showDialog(
    context: context,
    barrierDismissible: !u.mandatory,
    builder: (_) => PopScope(canPop: !u.mandatory, child: _UpdateDialog(u)),
  );
}

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo u;
  const _UpdateDialog(this.u);
  @override
  State<_UpdateDialog> createState() => _UD();
}

class _UD extends State<_UpdateDialog> {
  bool busy = false;
  double p = 0;
  String? err;

  Future<void> go() async {
    setState(() {
      busy = true;
      err = null;
      p = 0;
    });
    final e = await UpdateService.downloadAndInstall(widget.u, (v) => setState(() => p = v));
    if (!mounted) return;
    setState(() {
      busy = false;
      err = e == null ? null : (e == 'verify' ? Tr.t('فایل دانلود‌شده معتبر نیست') : e);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF120D24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: SN.line)),
      title: Text('${Tr.t('نسخهٔ جدید آماده است')}  ${widget.u.name}'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.u.notes.isNotEmpty) Text(widget.u.notes, style: const TextStyle(color: SN.mute, height: 1.8)),
        if (busy) ...[const SizedBox(height: 16), LinearProgressIndicator(value: p, color: SN.violet, backgroundColor: Colors.white12), const SizedBox(height: 6), Text(Tr.t('در حال دانلود…'), style: const TextStyle(fontSize: 12, color: SN.mute))],
        if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: const TextStyle(color: SN.bad))),
      ]),
      actions: [
        if (!widget.u.mandatory && !busy) TextButton(onPressed: () => Navigator.pop(context), child: Text(Tr.t('بعداً'))),
        TextButton(onPressed: busy ? null : go, child: Text(Tr.t('دانلود و نصب'), style: const TextStyle(fontWeight: FontWeight.w800))),
      ],
    );
  }
}
