# تثبيت نسخة iOS على آيفون حقيقي

الملف الناتج من البناء العادي **غير موقّع**، وهو جاهز للتوقيع. ثلاثة طرق (اختر واحدة):

## 1) توقيع محلي بحساب Apple مجاني (للتجربة فقط، 7 أيام)
- نزّل `Mishkat-User-unsigned.ipa` من Release `phase1-<commit>` وتحقق من `sha256`.
- افتحه بـ **Sideloadly** (Windows/Mac) أو **AltStore**، سجّل بمعرّف Apple، ثم ثبّت على الآيفون.
- على الآيفون: الإعدادات ← عام ← VPN وإدارة الجهاز ← الوثوق بالمطوّر، وفعّل «وضع المطوّر».
- لا تعمل بهذه الطريقة الإشعارات البعيدة (APNs) لأنها تحتاج حساباً مدفوعاً.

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
