# واجهة الخادم (Phase 2)

كل الأخطاء بشكل واحد: `{ "error": { "code", "message", "details"? } }`. الحد الأقصى لجسم الطلب 256KB.

## عامة (بدون مصادقة)
| الطلب | الوصف |
|---|---|
| `GET /health` | حالة الخادم |
| `GET /v1/config` | وثيقة الإعدادات `{version, updatedAt, config}` مع `ETag` و`304` عند عدم التغيّر |
| `GET /v1/messages?platform=ios\|android&appVersion=1.2.0` | الرسائل/الإعلانات المنشورة حاليًا والمناسبة للمنصة والإصدار (العاجل أولًا) |

## المطوّر (Bearer token)
| الطلب | الصلاحية |
|---|---|
| `POST /v1/admin/auth/login` `{username,password}` | — (محدود المعدل) |
| `POST /v1/admin/auth/refresh` `{refreshToken}` | — (يدوّر الرمز؛ إعادة استخدام رمز قديم تُنهي الجلسة) |
| `POST /v1/admin/auth/logout` | جلسة صالحة |
| `GET /v1/admin/me` | جلسة صالحة |
| `GET /v1/admin/config` | `config:read` |
| `PUT /v1/admin/config` `{config, baseVersion, note?}` | `config:write` — `409` إن لم يكن `baseVersion` هو الأحدث |
| `GET /v1/admin/config/versions[?limit]` / `GET …/versions/:v` | `config:read` |
| `POST /v1/admin/config/rollback` `{toVersion, note?}` | `config:write` — ينشئ نسخة **جديدة** ولا يحذف السجل |
| `GET/POST /v1/admin/messages`, `GET/PATCH/DELETE /v1/admin/messages/:id` | `messages:read` / `messages:write` |
| `GET /v1/admin/audit[?limit]` | `audit:read` |

## وثيقة الإعدادات (schema 1)
المعرّفات المسموحة (أقسام، ميزات، أزرار، ثيمات) ونطاقات الحركة وحدود الأطوال مصدرها الوحيد `packages/shared/design/tokens/*.json`، ومنها يُولَّد كود الخادم وكود Flutter (`node packages/shared/tool/generate.mjs`). الخادم يرفض أي مفتاح أو معرّف غير معروف، وأي رابط غير `https`، وأي قيمة حركة خارج النطاق الآمن.

## الأمان
- كلمات المرور: scrypt مع ملح عشوائي. الرموز عشوائية 256 بت وتُخزَّن مُجزّأة (SHA-256) فقط.
- جلسة الوصول 30 دقيقة، رمز التجديد 30 يومًا مع تدوير.
- قفل الحساب 15 دقيقة بعد 5 محاولات فاشلة؛ رسالة الخطأ نفسها للحساب المقفل أو غير الموجود أو الخاطئ.
- تحديد معدل: الدخول والتجديد 20/دقيقة لكل IP، والعام 240/دقيقة. `helmet` مفعّل.
- لا أسرار في المستودع. إنشاء أول مطوّر: `ADMIN_USERNAME=… ADMIN_PASSWORD=… node dist/cli.js create-admin` (كلمة المرور من البيئة، ≥12 حرفًا، 3 أنواع أحرف على الأقل).
