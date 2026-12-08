import 'package:flutter/material.dart';

/// Minimal translation helper: Tr.t('key'); keys are the Persian text, values map to English.
class Tr {
  static final ValueNotifier<String> lang = ValueNotifier('fa');
  static Map<String, String> en = {};
  static bool get isEn => lang.value == 'en';
  static String t(String fa) => isEn ? (en[fa] ?? fa) : fa;
  static TextDirection get dir => isEn ? TextDirection.ltr : TextDirection.rtl;
  static String digits(String s) {
    if (isEn) return s;
    const w = '0123456789';
    const f = '۰۱۲۳۴۵۶۷۸۹';
    var o = s;
    for (var i = 0; i < 10; i++) {
      o = o.replaceAll(w[i], f[i]);
    }
    return o;
  }
}
