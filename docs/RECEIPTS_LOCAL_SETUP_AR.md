# تهيئة سر أداة الحذف محليًا

هذه التهيئة تخص المشغّل الإداري المحلي في functions/maintenance.cjs. نشر الدالة عبر Supabase MCP لا يهيئ السر لهذا المشغّل. خدمة الصور المنشورة تستخدم أسرارها الحالية بالفعل.

1. افتح مشروع sarfiyat-app في لوحة Supabase، ثم إعدادات مفاتيح API. استخدم مفتاحًا إداريًا صالحًا للتخزين من نوع secret أو service_role؛ المفتاح publishable أو anon لا يكفي. لا ترسل المفتاح في المحادثة ولا تضفه إلى Flutter أو Git.
2. في PowerShell من مجلد المشروع، أدخله بإدخال مخفي إلى بيئة العملية فقط:

```powershell
$receiptSecretInput = Read-Host 'Supabase administrative storage key' -AsSecureString
$receiptSecretPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($receiptSecretInput)
try {
  $env:RECEIPTS_SERVICE_ROLE_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($receiptSecretPointer)
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($receiptSecretPointer)
  $receiptSecretInput.Dispose()
  Remove-Variable receiptSecretInput, receiptSecretPointer
}
```

لا تطبع متغير البيئة. هذا الإعداد ينتهي بإغلاق PowerShell، ولا تحفظه بـsetx أو في ملف ضمن المشروع. بعد الانتهاء، نفذ:

```powershell
Remove-Item Env:RECEIPTS_SERVICE_ROLE_KEY
```

راجع functions/README.md قبل أي تشغيل. أوامر check وplan للقراءة فقط. لا تبدأ apply على حساب حقيقي؛ اختبار القبول يستخدم مستخدمين وحسابات مؤقتة. الأداة تشترط تطابق قواعد الأقفال المنشورة، وتحتاج استئناف تحقق التنظيف بعد عشر دقائق على الأقل. القواعد الحالية غير منشورة لأن إصدار التطبيق المتوافق واختبارات الجهازين لم يُعتمدا بعد.
