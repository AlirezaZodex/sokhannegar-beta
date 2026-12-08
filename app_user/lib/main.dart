import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sn_core/sn_core.dart';
import 'core/app_state.dart';
import 'render/font_manager.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.I.init();
  try {
    await FontManager.prepare();
  } catch (_) {
    // fonts missing from assets: run scripts/fetch_fonts first (the app still starts, exports use fallback fonts)
  }
  runApp(const SnApp());
}

class SnApp extends StatelessWidget {
  const SnApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: Tr.lang,
      builder: (_, l, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SokhanNegar',
        theme: SN.theme('Vazirmatn'),
        locale: Locale(l),
        supportedLocales: const [Locale('fa'), Locale('en')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        builder: (c, child) => Directionality(textDirection: Tr.dir, child: child!),
        home: const SplashScreen(),
      ),
    );
  }
}
