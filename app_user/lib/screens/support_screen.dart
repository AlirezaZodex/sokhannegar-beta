import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import '../core/app_state.dart';
import '../core/config.dart';

const _cats = [
  ['bug', 'باگ', Icons.bug_report_rounded],
  ['q', 'سوال', Icons.help_outline_rounded],
  ['ad', 'تبلیغات در برنامه', Icons.campaign_rounded],
  ['idea', 'پیشنهاد', Icons.lightbulb_outline_rounded],
  ['acc', 'حساب کاربری', Icons.person_outline_rounded],
  ['vid', 'پردازش و خروجی', Icons.movie_filter_outlined],
];

Color _stColor(String s) => {'open': SN.blue, 'review': SN.warn, 'answered': SN.ok, 'closed': SN.mute}[s] ?? SN.mute;
String _stLabel(String s) => Tr.t({'open': 'باز', 'review': 'در حال بررسی', 'answered': 'پاسخ داده شد', 'closed': 'بسته'}[s] ?? s);

class SupportScreen extends StatefulWidget {
  final String? initialCategory;
  const SupportScreen({super.key, this.initialCategory});
  @override
  State<SupportScreen> createState() => _S();
}

class _S extends State<SupportScreen> with SingleTickerProviderStateMixin {
  late final TabController tc = TabController(length: 2, vsync: this);
  late String cat = widget.initialCategory ?? 'bug';
  String prio = 'mid';
  final subj = TextEditingController(), msg = TextEditingController(), link = TextEditingController();
  bool busy = false;
  List<dynamic> mine = [];
  bool loadingList = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loadingList = true);
    try {
      mine = await AppState.I.api.get('/api/tickets') as List;
    } catch (_) {}
    if (mounted) setState(() => loadingList = false);
  }

  Future<void> send() async {
    if (subj.text.trim().length < 3 || msg.text.trim().length < 3) {
      toast(context, Tr.t('عنوان و توضیحات را وارد کنید'));
      return;
    }
    setState(() => busy = true);
    try {
      final body = cat == 'ad' && link.text.trim().isNotEmpty ? '${msg.text.trim()}\n${link.text.trim()}' : msg.text.trim();
      await AppState.I.api.post('/api/tickets', {'category': cat, 'subject': subj.text.trim(), 'message': body, 'priority': prio, 'app_version': kVersionName, 'device': 'android'});
      subj.clear();
      msg.clear();
      link.clear();
      await _load();
      tc.animateTo(1);
      if (mounted) toast(context, Tr.t('تیکت ثبت شد'));
    } catch (e) {
      if (mounted) toast(context, AppState.I.friendlyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
        child: Container(
          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(16)),
          child: TabBar(controller: tc, dividerColor: Colors.transparent, indicatorSize: TabBarIndicatorSize.tab, indicator: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(13)), labelColor: Colors.white, unselectedLabelColor: SN.mute, tabs: [Tab(text: Tr.t('تیکت جدید')), Tab(text: Tr.t('تیکت‌های من'))]),
        ),
      ),
      Expanded(
        child: TabBarView(controller: tc, children: [
          ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 120), children: [
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
              children: [
                for (final c in _cats)
                  GestureDetector(
                    onTap: () => setState(() => cat = c[0] as String),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: cat == c[0] ? SN.violet.withOpacity(.25) : SN.card, border: Border.all(color: cat == c[0] ? SN.violet : SN.line)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(c[2] as IconData, color: cat == c[0] ? const Color(0xFFE9D5FF) : SN.mute), const SizedBox(height: 6), Text(Tr.t(c[1] as String), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: cat == c[0] ? Colors.white : SN.mute))]),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [for (final p in [['low', 'کم'], ['mid', 'عادی'], ['high', 'مهم']]) SnChip(Tr.t(p[1]), on: prio == p[0], onTap: () => setState(() => prio = p[0]))]),
            const SizedBox(height: 14),
            TextField(controller: subj, maxLength: 120, decoration: InputDecoration(hintText: Tr.t('عنوان'), counterText: '')),
            if (cat == 'ad') ...[const SizedBox(height: 10), TextField(controller: link, textDirection: TextDirection.ltr, decoration: InputDecoration(hintText: Tr.t('لینک تبلیغ')))],
            const SizedBox(height: 10),
            TextField(controller: msg, minLines: 5, maxLines: 8, maxLength: 4000, decoration: InputDecoration(hintText: Tr.t('توضیحات'), counterText: '')),
            const SizedBox(height: 12),
            GradientButton(label: Tr.t('ارسال تیکت'), busy: busy, onTap: send),
          ]),
          RefreshIndicator(
            onRefresh: _load,
            child: mine.isEmpty
                ? ListView(children: [Padding(padding: const EdgeInsets.all(60), child: Center(child: Text(loadingList ? '…' : Tr.t('تیکتی وجود ندارد'), style: const TextStyle(color: SN.mute))))])
                : ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 120), children: [
                    for (final t in mine)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketThread(id: t['id'] as int)));
                            _load();
                          },
                          child: Row(children: [
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t['subject'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 3), Text(Tr.digits('${t['code']}'), style: const TextStyle(color: SN.mute, fontSize: 12))])),
                            StatusChip(_stLabel(t['status']), _stColor(t['status'])),
                          ]),
                        ),
                      ),
                  ]),
          ),
        ]),
      ),
    ]);
    return widget.initialCategory != null
        ? Scaffold(appBar: SnAppBar(Tr.t('پشتیبانی')), extendBodyBehindAppBar: true, body: SnBackground(child: SafeArea(child: body)))
        : body;
  }
}

class TicketThread extends StatefulWidget {
  final int id;
  const TicketThread({super.key, required this.id});
  @override
  State<TicketThread> createState() => _T();
}

class _T extends State<TicketThread> {
  Map<String, dynamic>? t;
  final reply = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await AppState.I.api.get('/api/tickets/${widget.id}');
      if (mounted) setState(() => t = r as Map<String, dynamic>);
    } catch (e) {
      if (mounted) toast(context, AppState.I.friendlyError(e));
    }
  }

  Future<void> send() async {
    final v = reply.text.trim();
    if (v.isEmpty) return;
    try {
      final r = await AppState.I.api.post('/api/tickets/${widget.id}/reply', {'message': v});
      reply.clear();
      setState(() => t = r as Map<String, dynamic>);
    } catch (e) {
      if (mounted) toast(context, AppState.I.friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final closed = t?['status'] == 'closed';
    return Scaffold(
      appBar: SnAppBar(t?['code'] ?? '', actions: [if (t != null && !closed) TextButton(onPressed: () async { await AppState.I.api.post('/api/tickets/${widget.id}/close'); _load(); }, child: Text(Tr.t('بستن تیکت'), style: const TextStyle(color: SN.bad)))]),
      extendBodyBehindAppBar: true,
      body: SnBackground(
        child: t == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.fromLTRB(18, 70, 18, 10), children: [
                      Row(children: [Expanded(child: Text(t!['subject'], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), StatusChip(_stLabel(t!['status']), _stColor(t!['status']))]),
                      const SizedBox(height: 10),
                      for (final m in t!['messages'] as List)
                        Align(
                          alignment: m['author'] == 'admin' ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: Container(
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(gradient: m['author'] == 'admin' ? null : SN.grad, color: m['author'] == 'admin' ? SN.card : null, borderRadius: BorderRadius.circular(18), border: m['author'] == 'admin' ? Border.all(color: SN.line) : null),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(Tr.t(m['author'] == 'admin' ? 'پشتیبانی SokhanNegar' : 'شما'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white70)), const SizedBox(height: 2), Text(m['body'], style: const TextStyle(height: 1.8))]),
                          ),
                        ),
                    ]),
                  ),
                  if (!closed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Row(children: [
                        Expanded(child: TextField(controller: reply, decoration: InputDecoration(hintText: Tr.t('پاسخ شما…')))),
                        const SizedBox(width: 8),
                        GestureDetector(onTap: send, child: Container(width: 50, height: 50, decoration: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.send_rounded, color: Colors.white))),
                      ]),
                    ),
                ]),
              ),
      ),
    );
  }
}
