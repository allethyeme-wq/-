# الحصول على تخطيط المصحف من QUL (طريقة رسمية)

لا نستخدم أي ملف مجهول المصدر، ولا نستبدل بيانات المصحف بالتخمين.

## المصدر الرسمي
- صفحة التخطيط (KFGQPC 1421H، 15 سطراً × 604 صفحة): https://qul.tarteel.ai/mushaf_layouts/27
- قائمة التخطيطات: https://qul.tarteel.ai/mushaf_layouts
- الدليل: https://qul.tarteel.ai/docs/mushaf-layout و https://qul.tarteel.ai/docs/tutorial-mushaf-layout-end-to-end
- التنزيل يتطلب تسجيل الدخول بحساب مجاني (https://qul.tarteel.ai/users/sign_in)؛ لا أستطيع إنشاء حساب بدلك.

## الترخيص
QUL يعرض ترخيص كل مورد في صفحته (المعلوم لدينا: CC BY 4.0). **قبل الاستخدام**: افتح صفحة المورد وتأكد من نص الترخيص وشرط الإسناد، وأرسل لي النص الظاهر لأدرجه حرفياً في `docs/MUSHAF_LAYOUT_ATTRIBUTION.md` وفي شاشة التراخيص. لا يُعتمد الملف إن خالف ذلك.

## خطوات المالك
1. سجّل الدخول في QUL.
2. افتح صفحة التخطيط 27 ونزّل نسخة JSON (أو SQLite وأخبرني).
3. أعد تسمية الملف إلى `qul-layout.json` وضعه في `tools/mushaf/input/` في المستودع (رفع عبر GitHub: Add file → Upload files).
4. من تبويب Actions شغّل «Build mushaf from QUL layout».
5. لا يُستبدل `page-lines.json` إلا إذا زاد عدد الصفحات المطابقة لنص Tanzil عن 567/604؛ والتقرير في `docs/mushaf_layout/qul_report.txt`.

## بعد ذلك
لا يتغير نص القرآن (Tanzil) إطلاقاً؛ يُستخدم التخطيط لتوزيع الأسطر فقط.
