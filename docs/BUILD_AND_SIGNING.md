# البناء والتوقيع

## المخرجات الثلاثة

| الملف | الاسم الناتج | المنصة |
|---|---|---|
| تطبيق المستخدم | `Mishkat-User.apk` | Android |
| تطبيق المستخدم | `Mishkat-User-unsigned.ipa` | iPhone (غير موقّع) |
| لوحة التحكم | `Mishkat-Admin-unsigned.ipa` | iPhone (غير موقّع) |

الأسماء من `apps/*/platform/app_identity.json`. لا يُخلط بين الملفات: لكل تطبيق ناتجه.

## الفحص التلقائي والنشر
كل بناء يشغّل `tools/verify_apk.sh` أو `tools/verify_ipa.sh` ويطبع النتيجة وبصمة SHA-256 في سجل الـ Action.
خيار **publish** (للتطبيق الأساسي `mishkat` فقط) ينشر الملفات في GitHub pre-release باسم `phase1-<commit>`. تطبيق لوحة التحكم لا يُنشر أبداً، وملفاته في Artifacts فقط.

## Android (APK)
من GitHub: **Actions → Build Android APK → Run workflow**، واختر `mishkat` أو `admin`. ينزل الملف من Artifacts.

محلياً:
```bash
tools/bootstrap_platforms.sh apps/mishkat
cd apps/mishkat && flutter build apk --release
```
هذا البناء يستخدم توقيع debug الافتراضي لـ Flutter، ويصلح للتجربة والتثبيت المباشر.
للنشر على Google Play أنشئ keystore خاصاً بك محلياً، واحتفظ به خارج المستودع (`key.properties` و`*.jks` في `.gitignore`).

## iPhone: IPA غير موقّع
من GitHub: **Actions → Build unsigned iOS IPA → Run workflow** (يعمل على macOS runner بدون أي شهادة).

محلياً على Mac:
```bash
tools/bootstrap_platforms.sh apps/mishkat
cd apps/mishkat && flutter build ios --release --no-codesign
cd ../.. && tools/package_unsigned_ipa.sh apps/mishkat dist
```
السكربت يتحقق أن معرّف الحزمة يطابق هوية التطبيق قبل التغليف، ولا يقرأ ولا يكتب أي شهادة.

> **تنبيه:** هذا الملف **غير موقّع** ولا يُثبَّت على الآيفون كما هو.
> بناء IPA يحتاج macOS (أو GitHub runner)، ولا يمكن بناؤه على Linux.

## التوقيع المحلي (مسؤوليتك)
1. نزّل `Mishkat-User-unsigned.ipa` (و`Mishkat-Admin-unsigned.ipa`) على جهازك.
2. وقّعه بأداة التوقيع التي تستخدمها وشهادتك المحلية.
3. ثبّته على الآيفون.

قواعد:
- لا تضع الشهادة أو ملف التعريف أو كلمة مرورها داخل المستودع أو التطبيق.
- معرّفا الحزمة `app.mishkat.user` و`app.mishkat.admin` ثابتان لكل تطبيق. إن غيّرت المعرّف فغيّره في `app_identity.json` قبل البناء، لا بعده.
- شهادات التوقيع الشخصية غير المدفوعة عادة تنتهي صلاحيتها بعد فترة قصيرة، فيلزم إعادة التوقيع. هذا من جهة Apple وليس من المشروع.

## تغيير الهوية قبل النشر
المعرّفات الحالية افتراضية. عدّل `applicationId` و`iosBundleId` في `apps/*/platform/app_identity.json`
إلى نطاق تملكه قبل أي نشر، ثم شغّل `tools/bootstrap_platforms.sh` من جديد (`FORCE=1`).
