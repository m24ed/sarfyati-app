## خطوط التطبيق

التطبيق يستخدم خط **Cairo** عبر مكتبة `google_fonts` مباشرةً.

لا تحتاج لتحميل أي ملف خط — يُحمَّل تلقائياً من الإنترنت أول مرة
ثم يُخزَّن في cache الجهاز.

إذا أردت استخدام الخط offline، حمّل ملفات Cairo من:
https://fonts.google.com/specimen/Cairo

وضع الملفات هنا:
- Cairo-Regular.ttf
- Cairo-SemiBold.ttf  
- Cairo-Bold.ttf

ثم فعّل الـ fonts section في pubspec.yaml.
