# إعداد الإشعارات (FCM لـ Android وiPhone عبر APNs) — خطوات الربط النهائي

**لا مفاتيح ولا شهادات في المستودع.** كل ما يلي يُنفَّذ مرة واحدة عند توفر الحسابات.

## ما هو جاهز الآن (مختبر آلياً)
- الخادم: `POST /v1/devices` (تسجيل رمز الجهاز، عام ومحدود المعدل)، `DELETE /v1/devices`، ولوحة الإدارة: `GET/POST /v1/admin/notifications` و`POST /v1/admin/notifications/:id/send` بصلاحية `notifications:write`، إرسال مرة واحدة فقط، تنظيف الرموز غير الصالحة، سجل تدقيق.
- مزوّد `FcmProvider` (HTTP v1، توقيع JWT بمفتاح حساب الخدمة) مختبر بجهاز وهمي للشبكة؛ **لم يُجرَّب مع Firebase حقيقي**.
- لوحة الإدارة: صفحة «الإشعارات» (مسودة ثم إرسال بعد تأكيد)، ومفتاح الميزة `pushNotifications` يتحكم بتسجيل الأجهزة.
- التطبيق: `PushRegistrar` يسجّل الرمز مرة لكل رمز ويعيد المحاولة عند فشل الشبكة؛ مصدر الرمز حالياً `NoPushTokenSource` (لا يرسل شيئاً).

## ما يحتاج تدخلاً بشرياً (لا أستطيع تنفيذه دون حساباتك)
1. إنشاء مشروع Firebase، وإضافة تطبيق Android (معرّف الحزمة النهائي) وتطبيق iOS.
2. **iOS/APNs:** من Apple Developer أنشئ مفتاح APNs (`.p8`) وارفعه من Firebase Console ← Project settings ← Cloud Messaging. لا يُحفظ المفتاح في المستودع ولا في الخادم.
3. تنزيل `google-services.json` (Android) و`GoogleService-Info.plist` (iOS) ووضعهما في خطوة البناء من **أسرار CI** (GitHub Secrets) لا في المستودع. تفعيل Push Notifications وBackground Modes في مشروع iOS يلزمه توقيع بشهادة (غير متوفرة؛ ملفات IPA الحالية غير موقعة).
4. إضافة الحزمة `firebase_core` و`firebase_messaging` وكتابة `FirebaseTokenSource` تنفّذ `PushTokenSource` (طلب إذن الإشعارات ثم `getToken()` و`onTokenRefresh`). تُضاف في خطوة بعد توفر الملفات حتى لا ينكسر البناء الحالي.
5. على الخادم: إنشاء حساب خدمة بصلاحية Firebase Cloud Messaging، وحفظ ملف JSON **خارج المستودع**، وتشغيل الخادم بمتغير البيئة `FCM_SERVICE_ACCOUNT_FILE=/مسار/الملف.json`. بدون المتغير يعمل مزوّد لا يرسل شيئاً (للتطوير).
6. الأدمن الموجودون سابقاً لا يملكون صلاحيتي `notifications:*`؛ أنشئ حساباً جديداً أو حدّث صلاحياتهم.

## اختبار بعد الربط (على جهازين حقيقيين)
Android: تثبيت، قبول الإذن، ظهور الجهاز في لوحة الإدارة (العدّاد)، إرسال مسودة، وصول الإشعار والتطبيق مغلقاً. iPhone: الشيء نفسه بعد توقيع التطبيق. وتحقق من حذف الرمز عند إلغاء التثبيت (تنظيف الرموز غير الصالحة عند أول إرسال).

---
## نقاط الربط الجاهزة الآن (دفعة 16-12)
الربط لم يعد يتطلب تعديل كود، فقط توفير الأسرار:
- **Android (التطبيق):** أضف سراً في GitHub باسم `GOOGLE_SERVICES_JSON_B64` = محتوى `google-services.json` بترميز base64 (`base64 -w0 google-services.json`). عند وجوده يشغّل `build-android.yml` السكربت `tools/push/enable_firebase.py` الذي يضيف `firebase_core/firebase_messaging` ويستبدل `lib/push/push_source.dart` بنسخة Firebase (`tools/push/push_source_firebase.dart.tpl`) ويفعّل إضافة google-services في Gradle. بدون السر لا يتغير شيء.
- **الحالة:** هذا المسار **غير مجرَّب** مع مشروع Firebase حقيقي؛ قد تحتاج أول مرة تعديل نسخة إضافة google-services أو بنية Gradle حسب إصدار Flutter. سجل الخطوة يوضح السبب.
- **iOS:** يحتاج `GoogleService-Info.plist` وتوقيعاً بشهادة Apple وتفعيل Push Notifications؛ لا يمكن إكماله والـIPA غير موقعة. بعد توفرها نضيف خطوة مماثلة.
- **الخادم:** `FCM_SERVICE_ACCOUNT_FILE` خارج المستودع (انظر أعلاه).
- **ما أحتاجه منك فقط عند الوصول لهذه المرحلة:** ملف `google-services.json` (كسر base64)، ومعرّف الحزمة النهائي، وحساب الخدمة للخادم، ومفتاح APNs `.p8` يُرفع في Firebase Console بنفسك.
- **لا تعدّ الإشعارات مكتملة** قبل التجربة على جهازين حقيقيين (انظر قسم الاختبار).
