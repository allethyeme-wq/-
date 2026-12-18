# تثبيت نسخة iOS على آيفون حقيقي

الملف الناتج من البناء العادي **غير موقّع**، وهو جاهز للتوقيع. ثلاثة طرق (اختر واحدة):

## 1) تجربتك الشخصية الآن: Sideloadly بحساب Apple مجاني (بلا دفع)
الخطوات (على Windows أو Mac، والآيفون موصول بكابل):
1. من Release `phase1-<commit>` نزّل `Mishkat-User-unsigned.ipa` وتحقق من `sha256`. تطبيق الإدارة يُنزَّل من GitHub ← Actions ← آخر تشغيل «Build unsigned iOS IPA» (app=admin) ← Artifacts.
2. ثبّت Sideloadly (sideloadly.io)، وافتحه، ووصّل الآيفون وثق بالكمبيوتر.
3. اسحب ملف الـIPA إلى Sideloadly، واكتب معرّف Apple ID (يُفضَّل حساب مخصص للتجربة)، ثم اضغط Start. إن طلب كلمة مرور تطبيق (app-specific) فأنشئها من appleid.apple.com.
4. على الآيفون: الإعدادات ← الخصوصية والأمان ← **وضع المطوّر** (تفعيل وإعادة تشغيل)، ثم الإعدادات ← عام ← VPN وإدارة الجهاز ← الوثوق بحساب Apple ID.
5. افتح «مِشكاة». كل ما ينقصه بعد ذلك يُسجَّل في `docs/DEVICE_TEST_PLAN.md`.

حدود هذه الطريقة (قيود Apple لا قيود التطبيق): التوقيع ينتهي بعد **7 أيام** فيُعاد من Sideloadly، ولا يتجاوز **3 تطبيقات** نشطة (مِشكاة + الإدارة تكفيان)، ولا تعمل الإشعارات البعيدة (APNs) لأنها تحتاج حساباً مدفوعاً. بدل Sideloadly يمكن AltStore بالخطوات نفسها تقريباً.
**لم أجرّب هذه الخطوات على آيفون حقيقي** (لا جهاز لدي)؛ الـIPA يُبنى في CI فقط.

## 2) حساب Apple Developer مدفوع (99$ سنوياً): توقيع تلقائي في GitHub
أضف في GitHub ← Settings ← Secrets and variables ← Actions (لا تضعها في المستودع):
| السرّ | المحتوى |
|---|---|
| `IOS_CERT_P12_B64` | شهادة التوقيع `.p12` بصيغة base64 |
| `IOS_CERT_PASSWORD` | كلمة سر الـ`.p12` |
| `IOS_PROVISION_PROFILE_B64` | ملف `.mobileprovision` للمعرّف `app.mishkat.user` (وللإدارة معرّفها) بصيغة base64 |
| `IOS_TEAM_ID` | معرّف الفريق |
| `IOS_EXPORT_METHOD` | `development` أو `ad-hoc` أو `app-store` |

ثم شغّل **Actions ← Build signed iOS IPA**. إن لم تُضَف الأسرار يتوقف دون فعل شيء.
**الحالة:** الـworkflow مكتوب لكنه **لم يُختبر** (لا حساب Apple متاح لي).

## 3) توقيع يدوي على Mac بـ Xcode
Window ← Devices and Simulators ← اسحب الـIPA بعد إعادة توقيعه بـ `codesign`/`fastlane resign`.

## للإشعارات (APNs)
مفتاح `.p8` + Key ID + Team ID يُرفعان إلى Firebase ← Cloud Messaging، وملف `GoogleService-Info.plist`، وتمكين Push Notifications في معرّف التطبيق. التفاصيل في `docs/NOTIFICATIONS_SETUP.md`.
