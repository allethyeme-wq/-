# ما أحتاجه منك لإغلاق النواقص

## 1) مراجعة الأذكار شرعياً (لا يمكن أن أقوم بها نيابةً عنك)
- الملف: `docs/adhkar_review/REVIEW_SHEET.md` (277 ذكراً، كلٌّ بنصه ومصدره المنقول ودرجاته) و`reviews_template.csv`.
- ما المطلوب: شخص مؤهَّل (أنت أو من تثق به) يقارن كل نص بطبعة موثوقة، ويكتب في `reviews.csv` لكل صف: `approved` أو `corrected` (+النص الصحيح) أو `rejected`، مع اسم المراجع.
- بعدها: `python3 tools/adhkar/apply_review.py` ← تتحول العناصر المعتمدة إلى «موثّق + مراجعة بشرية: الاسم»، وما لم يُراجع يبقى موسوماً «قيد التدقيق» ولا يُسمّى موثّقاً أبداً.
- حالياً: موثّق آلياً (نص قرآني مطابق لتنزيل) 6 فقط؛ الباقي مطابقة آلية أو معلّق.

## 2) Firebase (أندرويد)
1. أنشئ مشروعاً في Firebase Console وأضف تطبيق Android بالمعرّف `app.mishkat.user` (من `apps/mishkat/platform/app_identity.json`).
2. نزّل `google-services.json` ← حوّله base64 وضعه كـ GitHub Secret باسم `GOOGLE_SERVICES_JSON_B64` (لا ترفعه إلى المستودع).
3. أنشئ Service Account (Firebase ← Project settings ← Service accounts) وضع ملفه في الخادم بمتغير `FCM_SERVICE_ACCOUNT_FILE` (خارج المستودع).
4. بعد الخطوتين، أُعيد البناء وتُفعَّل خطوة `enable_firebase.py` تلقائياً؛ ثم تجربة حقيقية على جهاز (لم تُختبر بعد).

## 3) APNs (iPhone)
- حساب Apple Developer مدفوع، مفتاح APNs (ملف `.p8` + Key ID + Team ID) يُرفع إلى Firebase ← Cloud Messaging، وملف `GoogleService-Info.plist`، وتوقيع التطبيق. بدونها يبقى الـIPA غير موقّع ولا تصل إشعارات iOS.

## 4) القارئ وفيديو النشر
- المنطق (توزيع زمن الآيات على أطوال المقاطع الصوتية) مختبَر آلياً بمحاكاة، لكنه **غير مكتمل** حتى يُسمح بالقرّاء (الإذن/الترخيص) وتُجرّبه على جهاز؛ القرّاء مغلقون افتراضياً.

## 5) اختبار الجهاز (حركات/صوت/بوصلة/إشعارات)
- اتبع `TESTING_ANDROID.md` و`TESTING_IPHONE.md`؛ ما زال هذا على عاتقك لأن البيئة لا تملك جهازاً.
