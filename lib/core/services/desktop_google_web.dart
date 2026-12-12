import 'dart:js_interop';

@JS('sarfiyatDesktop.signInWithGoogle')
external JSPromise<JSString> _signIn();
@JS('sarfiyatDesktop.cancelGoogleSignIn')
external JSPromise<JSAny?> _cancel();

Future<String> desktopGoogleSignIn() async => (await _signIn().toDart).toDart;
Future<void> cancelDesktopGoogleSignIn() async {
  await _cancel().toDart;
}
