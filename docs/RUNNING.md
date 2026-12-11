# تشغيل كل جزء

## المتطلبات
- Flutter (القناة stable، Dart ≥ 3.4)
- Node.js ≥ 20 (يُنصح 22)
- Docker (لقاعدة البيانات المحلية فقط)
- Xcode على macOS لبناء iPhone؛ Android SDK لبناء Android

## 1) حزمة التصميم المشتركة
```bash
node packages/shared/tool/generate.mjs          # يعيد توليد ملفات Dart بعد تعديل JSON
node packages/shared/tool/generate.mjs --check  # يفشل إذا كانت قديمة
cd packages/shared && flutter pub get && flutter analyze && flutter test
```

## 2) تطبيق مِشكاة
```bash
tools/bootstrap_platforms.sh apps/mishkat   # يولّد android/ وios/ ويطبق الهوية
cd apps/mishkat
flutter pub get
flutter test
flutter run                                  # على جهاز أو محاكي
```
تظهر في هذه المرحلة شاشة «مختبر التصميم» لتجربة الثيمات والأزرار والحركة. تُستبدل بالرئيسية في المرحلة 4.

## 3) تطبيق لوحة التحكم
```bash
tools/bootstrap_platforms.sh apps/admin
cd apps/admin
flutter pub get
flutter test
flutter run
```

## 4) الخادم

```bash
cd backend
export POSTGRES_PASSWORD=...              # كلمة مرور محلية لقاعدة التطوير (لا ترفعها)
docker compose up -d db                   # PostgreSQL محلي (اختياري؛ بدونه يعمل بذاكرة مؤقتة للتطوير فقط)
cp .env.example .env                      # ثم اضبط DATABASE_URL
npm install && npm run build
node dist/cli.js migrate                  # ينشئ الجداول (يعمل تلقائيًا عند تشغيل الخادم أيضًا)
ADMIN_USERNAME=owner ADMIN_PASSWORD='<كلمة مرور قوية>' node dist/cli.js create-admin
node dist/main.js                         # المنفذ 3000
npm test && npm run test:e2e              # وحدات + اختبار شامل على PostgreSQL (DATABASE_URL مطلوب للثاني)
```

الواجهة موثّقة في `docs/API.md`. الإنتاج: `Dockerfile` جاهز؛ المتغيرات `DATABASE_URL`, `PORT`, `TRUST_PROXY` (عدد الوسطاء العكسيين). الاستضافة لم تُحدَّد بعد.

## 5) ربط التطبيقين بالخادم
عنوان الخادم يُحقن وقت البناء فقط (لا يُكتب في الكود): `--dart-define=API_BASE_URL=https://…`.
في GitHub: Settings ← Variables ← `API_BASE_URL`؛ وسكربتات البناء تمرّره تلقائيًا. بدونه يعمل تطبيق المستخدم على الإعدادات الافتراضية الآمنة، وتعرض اللوحة رسالة «لم يُضبط عنوان الخادم».
