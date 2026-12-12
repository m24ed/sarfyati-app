import 'package:solar_icons/solar_icons.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';
import '../../core/services/desktop_google.dart';

class AuthController extends GetxController {
  static const desktop = bool.fromEnvironment('SARFIYAT_DESKTOP');
  final repository = Get.find<AppRepository>();
  final session = Get.find<SessionController>();
  final isRegister = false.obs;
  final busy = false.obs;
  final googleBusy = false.obs;
  final obscure = true.obs;
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();

  Future<void> submit() async {
    if (email.text.trim().isEmpty || password.text.length < 6) {
      showFailure('أدخل بريدًا صحيحًا وكلمة مرور من 6 أحرف على الأقل');
      return;
    }
    if (isRegister.value && name.text.trim().isEmpty) {
      showFailure('أدخل اسمك أولًا');
      return;
    }
    busy.value = true;
    try {
      if (isRegister.value) {
        await repository.register(name.text, email.text, password.text);
      } else {
        await repository.signIn(email.text, password.text);
      }
      await session.openSession();
    } on FirebaseAuthException catch (error) {
      showFailure(_message(error.code));
    } catch (error) {
      showFailure(error);
    } finally {
      busy.value = false;
    }
  }

  Future<void> google() async {
    busy.value = true;
    googleBusy.value = true;
    try {
      final result = await repository.signInWithGoogle();
      if (result != null) await session.openSession();
    } catch (error) {
      showFailure(error);
    } finally {
      googleBusy.value = false;
      busy.value = false;
    }
  }

  Future<void> resetPassword() async {
    if (!email.text.trim().contains('@')) {
      showFailure('اكتب بريد حسابك أولًا');
      return;
    }
    busy.value = true;
    try {
      await repository.resetPassword(email.text);
      Get.snackbar('كلمة المرور',
          'إذا كان البريد مسجلًا، ستصلك رسالة لتعيين كلمة المرور.');
    } catch (error) {
      showFailure(error);
    } finally {
      busy.value = false;
    }
  }

  String _message(String code) => switch (code) {
        'invalid-credential' => 'البريد أو كلمة المرور غير صحيحة',
        'email-already-in-use' => 'هذا البريد مستخدم مسبقًا',
        'invalid-email' => 'صيغة البريد الإلكتروني غير صحيحة',
        'weak-password' => 'كلمة المرور ضعيفة',
        _ => 'حدث خطأ في تسجيل الدخول ($code)',
      };

  @override
  void onClose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.onClose();
  }
}

class AuthPage extends StatelessWidget {
  AuthPage({super.key});

  final AuthController controller = Get.put(AuthController());

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Obx(() => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IconBadge(
                            SolarIconsOutline.wallet,
                            size: 72,
                          ),
                        ),
                        const SizedBox(height: 30),
                        Text(
                          controller.isRegister.value
                              ? 'أنشئ مساحتك المالية'
                              : 'مرحبًا بعودتك',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          controller.isRegister.value
                              ? 'ابدأ بتنظيم الحسابات والصناديق والعملاء.'
                              : 'سجّل الدخول لمتابعة مصروفاتك وسلفك.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        const SizedBox(height: 30),
                        if (controller.isRegister.value) ...[
                          TextField(
                            controller: controller.name,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'الاسم الكامل',
                              prefixIcon: Icon(SolarIconsOutline.userRounded),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextField(
                          controller: controller.email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'البريد الإلكتروني',
                            prefixIcon: Icon(SolarIconsOutline.letter),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (!controller.isRegister.value)
                          TextButton(
                            onPressed: controller.busy.value
                                ? null
                                : controller.resetPassword,
                            child: const Text('نسيت كلمة المرور؟'),
                          ),
                        TextField(
                          controller: controller.password,
                          obscureText: controller.obscure.value,
                          onSubmitted: (_) => controller.submit(),
                          decoration: InputDecoration(
                            labelText: 'كلمة المرور',
                            prefixIcon: const Icon(SolarIconsOutline.lock),
                            suffixIcon: IconButton(
                              onPressed: controller.obscure.toggle,
                              icon: Icon(controller.obscure.value
                                  ? SolarIconsOutline.eye
                                  : SolarIconsOutline.eyeClosed),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed:
                              controller.busy.value ? null : controller.submit,
                          child: controller.busy.value
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(controller.isRegister.value
                                  ? 'إنشاء الحساب'
                                  : 'تسجيل الدخول'),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed:
                              controller.busy.value ? null : controller.google,
                          icon:
                              const Icon(Icons.g_mobiledata_rounded, size: 28),
                          label: Text(controller.googleBusy.value
                              ? 'أكمل اختيار حسابك في المتصفح…'
                              : 'المتابعة باستخدام Google'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                        if (AuthController.desktop &&
                            controller.googleBusy.value)
                          TextButton(
                            onPressed: cancelDesktopGoogleSignIn,
                            child: const Text('إلغاء تسجيل الدخول'),
                          ),
                        const SizedBox(height: 18),
                        TextButton(
                          onPressed: () => controller.isRegister.toggle(),
                          child: Text(controller.isRegister.value
                              ? 'لديك حساب؟ سجّل الدخول'
                              : 'مستخدم جديد؟ أنشئ حسابًا'),
                        ),
                      ],
                    )),
              ),
            ),
          ),
        ),
      );
}
