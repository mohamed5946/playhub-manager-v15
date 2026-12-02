/// أرقام غربية دائمًا — قاعدة دائمة في التطبيق
library;

/// تحويل أي أرقام عربية مشرقية (٠-٩) أو فارسية/ممتدة (۰-۹) إلى أرقام
/// غربية (0-9). النص العربي يبقى عربيًا — الأرقام فقط إنجليزية.
/// يُطبَّق داخل كل منسّقات الأرقام المركزية (الأسعار، المؤقتات) فلا
/// يمكن لأي شاشة أن تعرض رقمًا مشرقيًا مهما كان مصدر القيمة.
String toWesternDigits(String input) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  const extended = '۰۱۲۳۴۵۶۷۸۹';
  final out = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final e = eastern.indexOf(ch);
    if (e >= 0) {
      out.write(e);
      continue;
    }
    final x = extended.indexOf(ch);
    if (x >= 0) {
      out.write(x);
      continue;
    }
    out.write(ch);
  }
  return out.toString();
}
