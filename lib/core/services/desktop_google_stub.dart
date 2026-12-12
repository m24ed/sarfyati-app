Future<String> desktopGoogleSignIn() =>
    Future.error(UnsupportedError('Desktop browser sign-in requires Electron'));
Future<void> cancelDesktopGoogleSignIn() async {}
