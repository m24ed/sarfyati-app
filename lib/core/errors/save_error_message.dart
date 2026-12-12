import 'package:firebase_core/firebase_core.dart';

String saveErrorMessage(Object error) {
  if (error is FirebaseException) {
    return error.code == 'permission-denied'
        ? 'تعذر الحفظ بصلاحيات الجلسة الحالية؛ أعد تسجيل الدخول.'
        : 'تعذر الاتصال. تحقق من الإنترنت ثم حاول مجددًا؛ لم نؤكد حفظ التغيير.';
  }
  if (error is FormatException) return error.message;
  if (error is StateError) return error.message;
  return 'تعذر إكمال العملية. حاول مجددًا.';
}
