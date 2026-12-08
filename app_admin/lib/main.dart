import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sn_core/sn_core.dart';
import 'api.dart';
import 'pages.dart';
import 'login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Adm.api.load();
  runApp(const AdminApp());
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SokhanNegar Admin',
        theme: SN.theme('Vazirmatn'),
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa'), Locale('en')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        navigatorKey: Adm.nav,
        home: Adm.api.signedIn ? const AdminShell() : const AdminLogin(),
      );
}
