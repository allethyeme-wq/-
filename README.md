# مِشكاة — Mishkat

تطبيق إسلامي شامل لـ Android وiPhone، مع تطبيق لوحة تحكم مستقل للمطور وخادم خلفي.
An Islamic app for Android and iPhone, with a standalone developer dashboard app and a backend.

> **الحالة: المرحلة 1 (الأساس) مكتملة ومتحقق منها على CI** (تحليل واختبارات Flutter وبناء APK وIPA غير موقّع). الهيكل ونظام التصميم المشترك (ثيمات، أزرار، أيقونات، حركة) جاهزة.
> لا يوجد بعد أي محتوى ديني (قرآن، أذكار...) عن قصد، لأنه لا يُضاف قبل التحقق من المصدر والترخيص. انظر [docs/PHASE1_REPORT.md](docs/PHASE1_REPORT.md).

## الأجزاء

| المجلد | المحتوى | التقنية |
|---|---|---|
| `apps/mishkat` | تطبيق المستخدم (Android + iPhone) | Flutter |
| `apps/admin` | لوحة تحكم المطور — تطبيق مستقل بهوية وملف تثبيت خاصين | Flutter |
| `packages/shared` | نظام التصميم المشترك: ثيمات، أزرار، أيقونات، حركة، مكونات | Flutter package |
| `backend` | الخادم: مصادقة المطور، الإعدادات عن بُعد، الرسائل، سجل العمليات | NestJS + PostgreSQL |
| `database` | مخططات ومهاجرات قاعدة البيانات | PostgreSQL |
| `content` | المحتوى الموثّق + سجل المصادر والتراخيص | — |
| `tools` | سكربتات البناء وتجهيز الهوية وحزم IPA غير الموقعة | bash/python |
| `docs` | التوثيق | — |
| `.github/workflows` | CI وبناء APK وIPA غير موقّع | GitHub Actions |

التطبيقان **مستقلان تماماً**: لكل منهما `applicationId`/`bundleId` واسم ناتج مختلف (`apps/*/platform/app_identity.json`)، ويشتركان فقط في حزمة التصميم.

## التوثيق
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — معمارية المشروع وقراراتها
- [docs/RUNNING.md](docs/RUNNING.md) — تشغيل كل جزء
- [docs/API.md](docs/API.md) — واجهة الخادم والأمان (المرحلة 2)
- [docs/PHASE2_REPORT.md](docs/PHASE2_REPORT.md) — تقرير المرحلة الثانية
- [docs/BUILD_AND_SIGNING.md](docs/BUILD_AND_SIGNING.md) — بناء APK وIPA غير موقّع وتوقيعه محلياً
- [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) — الثيمات والأزرار والحركة والأيقونات
- [docs/PHASE1_REPORT.md](docs/PHASE1_REPORT.md) — تقرير المرحلة الأولى

## تشغيل الاختبارات السريعة (بدون Flutter)

```bash
node packages/shared/tool/generate.mjs --check
node --test packages/shared/tool/test/*.test.mjs
node --test backend/test/*.test.ts
node --test tools/test/*.test.mjs
```

اختبارات Flutter (`flutter test`) تعمل في CI وعلى جهازك؛ انظر [docs/RUNNING.md](docs/RUNNING.md).

## الأسرار

لا تُضاف إلى المستودع أبداً: مفاتيح API، كلمات المرور، شهادات التوقيع (`.p12`, `.mobileprovision`, `.keystore`)، ملفات `.env`. جميعها في `.gitignore`. المتغيرات المطلوبة مذكورة في `backend/.env.example` بدون قيم.
