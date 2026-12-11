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
cp .env.example .env            # ثم عبّئ القيم محلياً (لا ترفع .env)
export POSTGRES_PASSWORD=...    # كلمة مرور محلية لقاعدة التطوير
docker compose up -d db
npm install
npm run start:dev               # GET http://localhost:3000/health
npm test
```
في المرحلة 1 يعمل مسار `/health` فقط. المصادقة والمحتوى تبدأ في المرحلة 2.
