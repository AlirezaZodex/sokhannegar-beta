import 'package:flutter/material.dart';

class SN {
  static const bg = Color(0xFF05040A);
  static const card = Color(0x0DFFFFFF);
  static const line = Color(0x17FFFFFF);
  static const text = Color(0xFFF4F1FF);
  static const mute = Color(0xFFA39CC4);
  static const violet = Color(0xFFA855F7);
  static const blue = Color(0xFF4F8CFF);
  static const pink = Color(0xFFF0ABFC);
  static const ok = Color(0xFF4ADE80);
  static const warn = Color(0xFFFBBF24);
  static const bad = Color(0xFFFB7185);
  static const grad = LinearGradient(colors: [Color(0xFF8B3DFF), Color(0xFF4F8CFF)], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static ThemeData theme(String fontFamily) => ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        fontFamily: fontFamily,
        colorScheme: const ColorScheme.dark(primary: violet, secondary: blue, surface: Color(0xFF120D24)),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xF21E1638),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: violet)),
          contentTextStyle: TextStyle(fontFamily: fontFamily, color: text),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0x0FFFFFFF),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: line, width: 1.5)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: line, width: 1.5)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: violet, width: 1.5)),
          hintStyle: const TextStyle(color: mute),
        ),
      );
}

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
}
