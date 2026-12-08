import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sn_core/sn_core.dart';
import 'api.dart';
import 'login.dart';

String fa(Object n) => n.toString().replaceAllMapped(RegExp(r'\d'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]);

/// Loads data with pull-to-refresh and re-fetch support.
class Loader extends StatefulWidget {
  final Future<dynamic> Function() load;
  final Widget Function(BuildContext, dynamic, Future<void> Function()) builder;
  const Loader({super.key, required this.load, required this.builder});
  @override
  State<Loader> createState() => _Ld();
}

class _Ld extends State<Loader> {
  dynamic data;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() => loading = true);
    final d = await Adm.run(widget.load, ctx: context);
    if (mounted) {
      setState(() {
        data = d;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (data == null) return Center(child: loading ? const CircularProgressIndicator() : TextButton(onPressed: reload, child: const Text('تلاش مجدد')));
    return RefreshIndicator(onRefresh: reload, child: widget.builder(context, data, reload));
  }
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _Sh();
}

class _Sh extends State<AdminShell> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [const DashboardPage(), const UsersPage(), const JobsPage(), const TicketsPage(), const MorePage()];
    final names = ['داشبورد', 'کاربران', 'پردازش‌ها', 'تیکت‌ها', 'بیشتر'];
    return Scaffold(
      body: SnBackground(child: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 0), child: Row(children: [Text(names[i], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)), const Spacer(), const Brand(size: 15), const SizedBox(width: 6), const BetaBadge()])),
        Expanded(child: pages[i]),
      ]))),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xEE140E28),
        indicatorColor: SN.violet.withOpacity(.3),
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'داشبورد'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'کاربران'),
          NavigationDestination(icon: Icon(Icons.movie_outlined), selectedIcon: Icon(Icons.movie), label: 'پردازش‌ها'),
          NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number), label: 'تیکت‌ها'),
          NavigationDestination(icon: Icon(Icons.apps), label: 'بیشتر'),
        ],
      ),
    );
  }
}

// ---------------- dashboard
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context) => Loader(
        load: () => Adm.api.get('/api/admin/dashboard'),
        builder: (c, d, _) {
          Widget stat(String l, Object v, IconData ic) => GlassCard(padding: const EdgeInsets.all(14), child: Row(children: [Icon(ic, color: SN.pink), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: const TextStyle(color: SN.mute, fontSize: 12)), Text(fa(v), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))]))]));
          final series = (d['series'] as List).cast<Map>();
          final mx = series.map((e) => e['total'] as int).fold<int>(1, math.max);
          Widget ring(String l, num v) => Column(children: [SizedBox(width: 70, height: 70, child: Stack(alignment: Alignment.center, children: [CircularProgressIndicator(value: v / 100, strokeWidth: 7, color: v > 85 ? SN.bad : SN.violet, backgroundColor: Colors.white12), Text('${fa(v.round())}٪', style: const TextStyle(fontWeight: FontWeight.w900))])), const SizedBox(height: 4), Text(l, style: const TextStyle(color: SN.mute, fontSize: 12))]);
          final gpu = d['gpu'] as Map?;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
            GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.2, children: [
              stat('کل کاربران', d['users_total'], Icons.people), stat('فعال ۲۴ ساعت', d['users_active_24h'], Icons.bolt),
              stat('پردازش موفق', d['jobs_done'], Icons.check_circle_outline), stat('پردازش ناموفق', d['jobs_failed'], Icons.error_outline),
              stat('صف فعلی', d['queue'], Icons.hourglass_bottom), stat('کاربر جدید ۷ روز', d['users_new_7d'], Icons.person_add_alt),
            ]),
            const SizedBox(height: 14),
            GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('پردازش‌های ۷ روز اخیر', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              SizedBox(height: 120, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final s in series)
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(fa(s['total']), style: const TextStyle(fontSize: 10)),
                    Container(height: 4 + 90.0 * (s['total'] as int) / mx, decoration: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(8))),
                    const SizedBox(height: 4),
                    Text(fa((s['day'] as String).substring(8)), style: const TextStyle(fontSize: 10, color: SN.mute)),
                  ]))),
              ])),
            ])),
            const SizedBox(height: 14),
            GlassCard(child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [ring('CPU', d['cpu']), ring('RAM', d['ram']), ring('دیسک', d['disk']), if (gpu != null) ring('GPU', gpu['util'])]),
              const SizedBox(height: 14),
              Row(children: [Icon(Icons.circle, size: 10, color: d['worker']['online'] ? SN.ok : SN.bad), const SizedBox(width: 8), Text('Worker: ${d['worker']['online'] ? 'آنلاین' : 'آفلاین'}')]),
              if (gpu != null) Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerRight, child: Text('${gpu['name']}', style: const TextStyle(color: SN.mute, fontSize: 12)))),
            ])),
          ]);
        },
      );
}

// ---------------- users
class UsersPage extends StatefulWidget {
  const UsersPage({super.key});
  @override
  State<UsersPage> createState() => _U();
}

class _U extends State<UsersPage> {
  String q = '';
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), child: TextField(decoration: const InputDecoration(hintText: 'جستجو (نام یا ایمیل)', prefixIcon: Icon(Icons.search)), onSubmitted: (v) => setState(() { q = v; k = UniqueKey(); }))),
        Expanded(
          child: Loader(
            key: k,
            load: () => Adm.api.get('/api/admin/users', q: {'q': q}),
            builder: (c, d, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
              for (final u in (d as List))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(u['name'], style: const TextStyle(fontWeight: FontWeight.w800)), Text(u['email'], textDirection: TextDirection.ltr, style: const TextStyle(color: SN.mute, fontSize: 12)), Text('${fa(u['jobs'])} پردازش • همزمان ${fa(u['max_concurrent_jobs'])}', style: const TextStyle(color: SN.mute, fontSize: 12))])),
                      Switch(value: u['is_active'], activeColor: SN.ok, onChanged: (v) async {
                        await Adm.run(() => Adm.api.patch('/api/admin/users/${u['id']}', {'is_active': v}), ctx: context);
                        reload();
                      }),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ]);
}

// ---------------- jobs
const _jobSt = {'queued': ['در صف', SN.warn], 'processing': ['در حال پردازش', SN.blue], 'transcribing': ['رونویسی', SN.violet], 'ready': ['تکمیل', SN.ok], 'failed': ['ناموفق', SN.bad], 'cancelled': ['لغو', SN.mute]};

class JobsPage extends StatefulWidget {
  const JobsPage({super.key});
  @override
  State<JobsPage> createState() => _J();
}

class _J extends State<JobsPage> {
  String st = '';
  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(height: 50, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), children: [
          Padding(padding: const EdgeInsets.only(left: 8), child: SnChip('همه', on: st == '', onTap: () => setState(() => st = ''))),
          for (final e in _jobSt.entries) Padding(padding: const EdgeInsets.only(left: 8), child: SnChip(e.value[0] as String, on: st == e.key, onTap: () => setState(() => st = e.key))),
        ])),
        Expanded(
          child: Loader(
            key: ValueKey(st),
            load: () => Adm.api.get('/api/admin/jobs', q: {'status': st}),
            builder: (c, d, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: [
              for (final j in (d as List))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(j['user'], textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w700)), Text('${(j['id'] as String).substring(0, 8)} • ${fa((j['duration_sec'] as num).round())} ثانیه • ${fa(j['progress'])}٪', style: const TextStyle(color: SN.mute, fontSize: 12)), if (j['error'] != null) Text(j['error'], style: const TextStyle(color: SN.bad, fontSize: 12))])),
                      StatusChip(_jobSt[j['status']]![0] as String, _jobSt[j['status']]![1] as Color),
                      if (['queued', 'processing', 'transcribing'].contains(j['status'])) IconButton(icon: const Icon(Icons.cancel_outlined, color: SN.bad), onPressed: () async {
                        await Adm.run(() => Adm.api.post('/api/admin/jobs/${j['id']}/cancel'), ctx: context);
                        reload();
                      }),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ]);
}

// ---------------- tickets
const _catName = {'bug': 'باگ', 'q': 'سوال', 'ad': 'تبلیغات', 'idea': 'پیشنهاد', 'acc': 'حساب', 'vid': 'پردازش/خروجی'};
const _tkSt = {'open': ['باز', SN.blue], 'review': ['در حال بررسی', SN.warn], 'answered': ['پاسخ داده شد', SN.ok], 'closed': ['بسته', SN.mute]};

class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key});
  @override
  State<TicketsPage> createState() => _T();
}

class _T extends State<TicketsPage> {
  String cat = '', st = '';
  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(height: 50, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), children: [
          Padding(padding: const EdgeInsets.only(left: 8), child: SnChip('همه', on: cat == '', onTap: () => setState(() => cat = ''))),
          for (final e in _catName.entries) Padding(padding: const EdgeInsets.only(left: 8), child: SnChip(e.value, on: cat == e.key, onTap: () => setState(() => cat = e.key))),
        ])),
        SizedBox(height: 46, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), children: [
          Padding(padding: const EdgeInsets.only(left: 8), child: SnChip('همهٔ وضعیت‌ها', on: st == '', onTap: () => setState(() => st = ''))),
          for (final e in _tkSt.entries) Padding(padding: const EdgeInsets.only(left: 8), child: SnChip(e.value[0] as String, on: st == e.key, onTap: () => setState(() => st = e.key))),
        ])),
        Expanded(
          child: Loader(
            key: ValueKey('$cat|$st'),
            load: () => Adm.api.get('/api/admin/tickets', q: {'category': cat, 'status': st}),
            builder: (c, d, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: [
              if ((d as List).isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('تیکتی وجود ندارد', style: TextStyle(color: SN.mute)))),
              for (final t in d)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketPage(id: t['id'])));
                      reload();
                    },
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t['subject'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)), Text('${t['code']} • ${t['user']} • ${_catName[t['category']]}', style: const TextStyle(color: SN.mute, fontSize: 12))])),
                      StatusChip(_tkSt[t['status']]![0] as String, _tkSt[t['status']]![1] as Color),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ]);
}

class TicketPage extends StatefulWidget {
  final int id;
  const TicketPage({super.key, required this.id});
  @override
  State<TicketPage> createState() => _TP();
}

class _TP extends State<TicketPage> {
  final reply = TextEditingController();
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const SnAppBar('تیکت'),
        extendBodyBehindAppBar: true,
        body: SnBackground(
          child: SafeArea(
            child: Loader(
              key: k,
              load: () => Adm.api.get('/api/admin/tickets/${widget.id}'),
              builder: (c, t, reload) => Column(children: [
                Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 66, 16, 8), children: [
                  Text(t['subject'], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  Text('${t['user']} • ${t['email']}\nنسخه: ${t['app_version']}  دستگاه: ${t['device']}', style: const TextStyle(color: SN.mute, fontSize: 12, height: 1.7)),
                  const SizedBox(height: 10),
                  for (final m in t['messages'] as List)
                    Align(
                      alignment: m['author'] == 'admin' ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(gradient: m['author'] == 'admin' ? SN.grad : null, color: m['author'] == 'admin' ? null : SN.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: SN.line)),
                        child: Text(m['body'], style: const TextStyle(height: 1.8)),
                      ),
                    ),
                ])),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: TextField(controller: reply, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'پاسخ…'))),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () async {
                          if (reply.text.trim().isEmpty) return;
                          await Adm.run(() => Adm.api.post('/api/admin/tickets/${widget.id}/reply', {'message': reply.text}), ctx: context);
                          reply.clear();
                          setState(() => k = UniqueKey());
                        },
                        child: Container(width: 50, height: 50, decoration: BoxDecoration(gradient: SN.grad, borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.send_rounded)),
                      ),
                    ]),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      TextButton(onPressed: () async { await Adm.run(() => Adm.api.post('/api/admin/tickets/${widget.id}/status', {'status': 'review'}), ctx: context); setState(() => k = UniqueKey()); }, child: const Text('در حال بررسی')),
                      TextButton(onPressed: () async { await Adm.run(() => Adm.api.post('/api/admin/tickets/${widget.id}/status', {'status': 'closed'}), ctx: context); setState(() => k = UniqueKey()); }, child: const Text('بستن', style: TextStyle(color: SN.bad))),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

// ---------------- more
class MorePage extends StatelessWidget {
  const MorePage({super.key});
  @override
  Widget build(BuildContext context) {
    Widget item(IconData i, String t, Widget Function() page) => ListTile(leading: Icon(i, color: SN.pink), title: Text(t), trailing: const Icon(Icons.chevron_left, color: SN.mute), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Subpage(t, page())))); 
    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(padding: EdgeInsets.zero, child: Column(children: [
        item(Icons.campaign, 'بنر تبلیغات', () => const AdsPage()),
        item(Icons.system_update, 'به‌روزرسانی برنامه', () => const UpdatesPage()),
        item(Icons.memory, 'تنظیمات هوش مصنوعی', () => const AiPage()),
        item(Icons.dns, 'سیستم', () => const SystemPage()),
        item(Icons.history, 'گزارش فعالیت', () => const AuditPage()),
      ])),
      const SizedBox(height: 14),
      GlassCard(padding: EdgeInsets.zero, child: ListTile(leading: const Icon(Icons.logout, color: SN.bad), title: const Text('خروج', style: TextStyle(color: SN.bad)), onTap: () async {
        await Adm.api.signOut();
        if (context.mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AdminLogin()), (r) => false);
      })),
      const SizedBox(height: 14),
      Center(child: Text('v$kAdminVersion  ($kApiBase)', style: const TextStyle(color: SN.mute, fontSize: 12), textDirection: TextDirection.ltr)),
    ]);
  }
}

class Subpage extends StatelessWidget {
  final String title;
  final Widget child;
  const Subpage(this.title, this.child, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: SnAppBar(title), extendBodyBehindAppBar: true, body: SnBackground(child: SafeArea(child: Padding(padding: const EdgeInsets.only(top: 56), child: child))));
}

// ---------------- ads
class AdsPage extends StatefulWidget {
  const AdsPage({super.key});
  @override
  State<AdsPage> createState() => _A();
}

class _A extends State<AdsPage> {
  Key k = UniqueKey();
  final title = TextEditingController(), link = TextEditingController();
  String? img;
  bool busy = false;
  @override
  Widget build(BuildContext context) => Loader(
        key: k,
        load: () => Adm.api.get('/api/admin/ads'),
        builder: (c, d, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          GlassCard(child: Column(children: [
            const Align(alignment: Alignment.centerRight, child: Text('ثبت بنر جدید', style: TextStyle(fontWeight: FontWeight.w800))),
            const SizedBox(height: 10),
            TextField(controller: title, decoration: const InputDecoration(hintText: 'عنوان داخلی')),
            const SizedBox(height: 8),
            TextField(controller: link, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'https://')),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () async {
              final r = await FilePicker.platform.pickFiles(type: FileType.image);
              if (r?.files.single.path != null) setState(() => img = r!.files.single.path);
            }, icon: const Icon(Icons.image), label: Text(img == null ? 'انتخاب تصویر (۹۰۰×۳۰۰)' : img!.split('/').last)),
            const SizedBox(height: 12),
            GradientButton(label: 'انتشار بنر', busy: busy, onTap: () async {
              if (title.text.trim().isEmpty || !link.text.startsWith('http') || img == null) { toast(context, 'عنوان، لینک و تصویر را وارد کنید'); return; }
              setState(() => busy = true);
              await Adm.run(() => Adm.api.upload('/api/admin/ads', {'title': title.text.trim(), 'link': link.text.trim(), 'publish': 'true'}, {'image': img!}), ctx: context);
              title.clear(); link.clear(); img = null;
              setState(() { busy = false; k = UniqueKey(); });
            }),
          ])),
          const SizedBox(height: 14),
          for (final a in (d as List))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(padding: const EdgeInsets.all(10), child: Column(children: [
                ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 3, child: Image.network('$kApiBase${a['image_url']}', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black26)))),
                Row(children: [
                  Expanded(child: Text(a['title'], style: const TextStyle(fontWeight: FontWeight.w700))),
                  Switch(value: a['active'], activeColor: SN.ok, onChanged: (v) async { await Adm.run(() => Adm.api.post('/api/admin/ads/${a['id']}/active', {'active': v}), ctx: context); reload(); }),
                  IconButton(icon: const Icon(Icons.delete_outline, color: SN.bad), onPressed: () async { await Adm.run(() => Adm.api.delete('/api/admin/ads/${a['id']}'), ctx: context); reload(); }),
                ]),
              ])),
            ),
        ]),
      );
}

// ---------------- updates
class UpdatesPage extends StatefulWidget {
  const UpdatesPage({super.key});
  @override
  State<UpdatesPage> createState() => _Up();
}

class _Up extends State<UpdatesPage> {
  Key k = UniqueKey();
  final name = TextEditingController(), code = TextEditingController(), minc = TextEditingController(text: '1'), notes = TextEditingController();
  bool mandatory = false, busy = false;
  String? apk;
  double prog = 0;
  @override
  Widget build(BuildContext context) => Loader(
        key: k,
        load: () => Adm.api.get('/api/admin/updates'),
        builder: (c, d, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          GlassCard(child: Column(children: [
            const Align(alignment: Alignment.centerRight, child: Text('انتشار نسخهٔ جدید', style: TextStyle(fontWeight: FontWeight.w800))),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: () async {
              final r = await FilePicker.platform.pickFiles(type: FileType.any);
              final p = r?.files.single.path;
              if (p != null && p.toLowerCase().endsWith('.apk')) { setState(() => apk = p); } else if (p != null) { toast(context, 'فقط فایل APK'); }
            }, icon: const Icon(Icons.android), label: Text(apk == null ? 'انتخاب فایل APK' : apk!.split('/').last)),
            const SizedBox(height: 8),
            Row(children: [Expanded(child: TextField(controller: name, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: '1.0.1-beta'))), const SizedBox(width: 8), Expanded(child: TextField(controller: code, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'کد نسخه')))]),
            const SizedBox(height: 8),
            TextField(controller: minc, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'حداقل کد نسخهٔ پشتیبانی‌شده')),
            const SizedBox(height: 8),
            TextField(controller: notes, minLines: 3, maxLines: 5, decoration: const InputDecoration(hintText: 'یادداشت انتشار')),
            SwitchListTile(value: mandatory, onChanged: (v) => setState(() => mandatory = v), title: const Text('به‌روزرسانی اجباری'), activeColor: SN.violet),
            if (busy) LinearProgressIndicator(value: prog, color: SN.violet),
            const SizedBox(height: 8),
            GradientButton(label: 'آپلود و انتشار', busy: busy, onTap: () async {
              if (apk == null || name.text.trim().isEmpty || int.tryParse(code.text) == null) { toast(context, 'فایل APK، نام و کد نسخه را وارد کنید'); return; }
              setState(() { busy = true; prog = 0; });
              await Adm.run(() => Adm.api.upload('/api/admin/updates', {'version_name': name.text.trim(), 'version_code': code.text.trim(), 'min_supported_code': minc.text.trim(), 'mandatory': '$mandatory', 'notes': notes.text, 'publish': 'true'}, {'apk': apk!}, onProgress: (v) => setState(() => prog = v)), ctx: context);
              setState(() { busy = false; apk = null; k = UniqueKey(); });
            }),
          ])),
          const SizedBox(height: 14),
          for (final v in (d as List))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${v['version_name']}  (${fa(v['version_code'])})', textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800)), Text(v['mandatory'] ? 'اجباری' : 'اختیاری', style: const TextStyle(color: SN.mute, fontSize: 12)), Text('${fa(((v['size'] as int) / 1048576).toStringAsFixed(1))} MB', style: const TextStyle(color: SN.mute, fontSize: 12))])),
                if (v['published']) const StatusChip('فعال', SN.ok) else TextButton(onPressed: () async { await Adm.run(() => Adm.api.post('/api/admin/updates/${v['id']}/publish'), ctx: context); reload(); }, child: const Text('انتشار / بازگشت')),
                if (v['published']) TextButton(onPressed: () async { await Adm.run(() => Adm.api.post('/api/admin/updates/${v['id']}/unpublish'), ctx: context); reload(); }, child: const Text('لغو انتشار')),
              ])),
            ),
          const Padding(padding: EdgeInsets.all(8), child: Text('توجه: اندروید اجازهٔ برگشت به نسخهٔ پایین‌تر را نمی‌دهد؛ «بازگشت» فقط نسخهٔ پیشنهادی را عوض می‌کند و برای کاربران جدید/به‌روزرسانی‌نشده اعمال می‌شود.', style: TextStyle(color: SN.mute, fontSize: 12, height: 1.8))),
        ]),
      );
}

// ---------------- AI
class AiPage extends StatefulWidget {
  const AiPage({super.key});
  @override
  State<AiPage> createState() => _Ai();
}

class _Ai extends State<AiPage> {
  Map<String, dynamic>? s;
  @override
  Widget build(BuildContext context) => Loader(
        load: () async => s ??= Map<String, dynamic>.from(await Adm.api.get('/api/admin/ai')),
        builder: (c, d, _) {
          final m = d as Map<String, dynamic>;
          Widget seg(String key, List<String> opts) => Wrap(spacing: 8, children: [for (final o in opts) SnChip(o, on: m[key] == o, onTap: () => setState(() => m[key] = o))]);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مدل تشخیص گفتار'), const SizedBox(height: 8), seg('model_size', ['tiny', 'base', 'small', 'medium']),
              const SizedBox(height: 16), const Text('پردازنده'), const SizedBox(height: 8), seg('device', ['auto', 'cpu', 'cuda']),
              SwitchListTile(value: m['multilingual'], onChanged: (v) => setState(() => m['multilingual'] = v), title: const Text('تشخیص زبان هر جمله (فارسی + انگلیسی)'), activeColor: SN.violet, contentPadding: EdgeInsets.zero),
              Text('پردازش همزمان: ${fa(m['worker_concurrency'])}'),
              Slider(value: (m['worker_concurrency'] as num).toDouble(), min: 1, max: 4, divisions: 3, activeColor: SN.violet, onChanged: (v) => setState(() => m['worker_concurrency'] = v.round())),
              Text('حداکثر طول ویدیو: ${fa((m['max_duration_sec'] as int) ~/ 60)} دقیقه'),
              Slider(value: ((m['max_duration_sec'] as int) ~/ 60).toDouble(), min: 1, max: 30, divisions: 29, activeColor: SN.violet, onChanged: (v) => setState(() => m['max_duration_sec'] = v.round() * 60)),
              const SizedBox(height: 10),
              GradientButton(label: 'ذخیرهٔ تنظیمات', onTap: () async {
                final r = await Adm.run(() => Adm.api.put('/api/admin/ai', {for (final e in m.entries) if (e.key != 'translation_enabled') e.key: e.value}), ctx: context);
                if (r != null && context.mounted) toast(context, 'ذخیره شد');
              }),
            ])),
          ]);
        },
      );
}

// ---------------- system
class SystemPage extends StatelessWidget {
  const SystemPage({super.key});
  @override
  Widget build(BuildContext context) => Loader(
        load: () => Adm.api.get('/api/admin/system'),
        builder: (c, d, reload) {
          String mb(num b) => '${fa((b / 1048576).toStringAsFixed(1))} MB';
          final st = d['storage'] as Map;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            GlassCard(child: Column(children: [
              _kv('پایگاه داده', '${d['database']['kind']} ${d['database']['ok'] ? '✓' : '✗'}'),
              _kv('Worker', d['worker']['online'] ? 'آنلاین' : 'آفلاین'),
              _kv('فایل صوتی موقت', mb(st['audio_tmp'])), _kv('نسخه‌های APK', mb(st['updates'])), _kv('بنرها', mb(st['ads'])), _kv('پشتیبان‌ها', mb(st['backups'])),
              _kv('فضای آزاد دیسک', mb(d['disk']['free'])),
              const SizedBox(height: 12),
              GradientButton(label: 'پشتیبان‌گیری از پایگاه داده', onTap: () async {
                final r = await Adm.run(() => Adm.api.post('/api/admin/system/backup'), ctx: context);
                if (r != null && context.mounted) { toast(context, 'انجام شد'); reload(); }
              }),
            ])),
          ]);
        },
      );
  Widget _kv(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(k, style: const TextStyle(color: SN.mute)), Text(v, textDirection: TextDirection.ltr)]));
}

class AuditPage extends StatelessWidget {
  const AuditPage({super.key});
  @override
  Widget build(BuildContext context) => Loader(
        load: () => Adm.api.get('/api/admin/audit'),
        builder: (c, d, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          for (final a in (d as List)) Padding(padding: const EdgeInsets.only(bottom: 8), child: GlassCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a['action'], textDirection: TextDirection.ltr), Text('${a['admin']} • ${(a['created_at'] as String).substring(0, 16).replaceFirst('T', ' ')}', style: const TextStyle(color: SN.mute, fontSize: 11.5))]))),
        ]),
      );
}
