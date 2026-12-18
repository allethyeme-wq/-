/// Arabic labels for the ids the server controls. Unknown ids fall back to the id itself.
const Map<String, String> kSectionLabels = <String, String>{
  'home': 'الرئيسية',
  'quran': 'القرآن',
  'adhkar': 'الأذكار',
  'namesOfAllah': 'أسماء الله',
  'tasbih': 'التسبيح',
  'prayer': 'الصلاة',
  'learn': 'التعلّم',
  'hifz': 'الحفظ',
  'poetry': 'الشعر',
  'publishQuran': 'نشر القرآن',
  'mediaLibrary': 'مكتبة الوسائط',
  'settings': 'الإعدادات',
};

const Map<String, String> kFeatureLabels = <String, String>{
  'tafsir': 'التفسير',
  'recitation': 'التلاوة',
  'reciterAlafasy': 'قارئ: مشاري العفاسي',
  'reciterSudais': 'قارئ: عبدالرحمن السديس',
  'reciterMasad': 'قارئ: عبدالرحمن مسعد (استثناء)',
  'repeatAyah': 'تكرار الآية',
  'bookmarks': 'العلامات المرجعية',
  'favorites': 'المفضلة',
  'shareImages': 'مشاركة الصور',
  'videoCreation': 'إنشاء الفيديو',
  'naturalSounds': 'الأصوات الطبيعية',
  'mediaDownloads': 'تنزيل الوسائط',
  'quizzes': 'الاختبارات',
  'prayerNotifications': 'إشعارات الصلاة',
  'memorization': 'تدريب الحفظ والمراجعة',
  'pushNotifications': 'إشعارات الدفع (من لوحة الإدارة)',
  'adhkarShowAutoMatched': 'عرض الأذكار المطابقة آلياً (تشكيلها قيد التدقيق)',
};

const Map<String, String> kMotionLabels = <String, String>{
  'micro': 'الحركة الدقيقة',
  'button': 'الأزرار',
  'page': 'الانتقال بين الصفحات',
  'overlay': 'النوافذ المنبثقة',
  'celebrate': 'الاحتفال',
};

String labelOf(Map<String, String> table, String id) => table[id] ?? id;

const Map<String, String> kMessageTypeLabels = <String, String>{
  'info': 'معلومة',
  'success': 'نجاح',
  'warning': 'تنبيه',
  'urgent': 'عاجل',
};

const Map<String, String> kStatusLabels = <String, String>{
  'live': 'منشورة',
  'scheduled': 'مجدولة',
  'paused': 'متوقفة',
  'expired': 'منتهية',
};

/// Arabic names for the app texts the server can override (unknown keys fall back to the key).
const Map<String, String> kTextLabels = <String, String>{
  'developer.title': 'عنوان صفحة «عن المطوّر»',
  'maintenance.title': 'عنوان شاشة الصيانة',
  'update.title': 'عنوان شاشة التحديث',
};
