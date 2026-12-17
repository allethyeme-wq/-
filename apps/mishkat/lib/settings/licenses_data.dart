/// Attribution and rights status of every content source, shown in Settings.
/// Status is stated honestly: items waiting for written permission are marked so.
class LicenseItem {
  const LicenseItem(this.name, this.role, this.license, this.status, this.url);
  final String name;
  final String role;
  final String license;
  final String status;
  final String url;
}

const List<LicenseItem> kLicenseItems = <LicenseItem>[
  LicenseItem('Tanzil Project', 'نص المصحف (العثماني، حفص عن عاصم) وبيانات الصفحات والأجزاء',
      'CC BY 3.0 — النص دون تعديل مع الإسناد', 'موثّق', 'https://tanzil.net'),
  LicenseItem('KFGQPC — مجمع الملك فهد لطباعة المصحف الشريف', 'خط حفص العثماني (الإصدار ٢٫٠)',
      'ترخيص مضمّن في الخط: استخدام ونسخ وتوزيع مجاني دون بيع أو تعديل', 'موثّق',
      'https://quranenc.com/ar/home/download'),
  LicenseItem('QuranEnc.com', 'التفسير الميسر (مجمع الملك فهد) — النص دون تعديل',
      'شروط QuranEnc: عدم التعديل مع الإسناد وذكر المصدر', 'موثّق', 'https://quranenc.com'),
  LicenseItem('أسماء الله الحسنى (٩٩)', 'اجتهاد في جمع ٩٩ اسماً على قائمة ابن عثيمين في القواعد المثلى؛ أدلة القرآن من Tanzil وتفسير الآية من الميسر، وأدلة السنة بدرجات المحدّثين؛ المعاني صياغة أصلية موجزة', 'نص Tanzil وتفسير QuranEnc دون تعديل', 'موثّق', 'https://quranenc.com'),
  LicenseItem('IBM Plex Sans Arabic', 'خط الواجهة العربي', 'SIL OFL 1.1', 'موثّق', 'https://github.com/IBM/plex'),
  LicenseItem('GeoNames', 'قائمة المدن وإحداثياتها ومناطقها الزمنية', 'CC BY 4.0', 'موثّق', 'https://www.geonames.org'),
  LicenseItem('adhan_dart', 'مكتبة حساب مواقيت الصلاة', 'MIT', 'موثّق', 'https://pub.dev/packages/adhan_dart'),
  LicenseItem('everyayah.com', 'تلاوات العفاسي والسديس (ملف لكل آية)', 'لا ترخيص صريح',
      'بانتظار إذن كتابي — معطّل افتراضياً', 'https://everyayah.com'),
  LicenseItem('nourelquran.com', 'تلاوات عبدالرحمن مسعد المتاحة', 'جميع الحقوق محفوظة',
      'بانتظار إذن كتابي — معطّل افتراضياً', 'https://www.nourelquran.com/swars-143.html'),
  LicenseItem('KFGQPC عبر QUL', 'توزيع أسطر صفحات المصحف (أرقام فقط، ٥٦٧ صفحة؛ الباقي نص منساب)',
      'CC BY 4.0 وفق QUL — ينتظر تأكيد المالك لنسخة التنزيل', 'قيد التأكيد',
      'https://qul.tarteel.ai'),
];
