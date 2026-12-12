import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:sarfiyat_app/core/models/list_receipt.dart';
import 'package:sarfiyat_app/core/services/receipt_capture_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('google_mlkit_document_scanner');
  test('scanner cancellation releases the scanner without reporting failure',
      () async {
    var closed = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'vision#startDocumentScanner') {
        throw PlatformException(
            code: 'DocumentScanner', message: 'Operation cancelled');
      }
      if (call.method == 'vision#closeDocumentScanner') closed = true;
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    expect(await ReceiptCaptureService().capture(scan: true, scopeKey: 'test'),
        isNull);
    expect(closed, isTrue);
  });
  test('scanner handles an empty result and releases resources', () async {
    var closed = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'vision#startDocumentScanner') {
        return <String, dynamic>{'pdf': null, 'images': null};
      }
      closed = call.method == 'vision#closeDocumentScanner';
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    expect(await ReceiptCaptureService().capture(scan: true, scopeKey: 'test'),
        isNull);
    expect(closed, isTrue);
  });
  group('Receipt image upload validation', () {
    test('accepts JPEG and PNG signatures, not a renamed arbitrary file', () {
      expect(
          ReceiptCaptureService.contentType(
              Uint8List.fromList([255, 216, 255, 0])),
          'image/jpeg');
      expect(
          ReceiptCaptureService.contentType(
              Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0])),
          'image/png');
      expect(
          () => ReceiptCaptureService.contentType(
              Uint8List.fromList('%PDF'.codeUnits)),
          throwsFormatException);
    });
    test('rejects empty and oversized uploads before contacting remote storage',
        () {
      expect(() => ReceiptCaptureService.contentType(Uint8List(0)),
          throwsFormatException);
      final oversized = Uint8List(ReceiptCaptureService.maxBytes + 1);
      oversized.setAll(0, [255, 216, 255]);
      expect(() => ReceiptCaptureService.contentType(oversized),
          throwsFormatException);
    });
  });
  test('wallet receipt paths are isolated by user and account paths by list',
      () {
    const wallet = ReceiptScope.wallet(listId: 'shopping');
    expect(wallet.imagePath('alice', 'r1'),
        'users/alice/wallets/personal/lists/shopping/receipts/alice/r1');
    expect(
        wallet.imagePath('alice', 'r1'), isNot(wallet.imagePath('bob', 'r1')));
    const account = ReceiptScope.account(accountId: 'a1', listId: 'l1');
    expect(account.imagePath('alice', 'r1'),
        'accounts/a1/lists/l1/receipts/alice/r1');
    const sublist = ReceiptScope.accountSublist(
      accountId: 'a1',
      listId: 'l1',
      sublistId: 's1',
    );
    expect(
      sublist.imagePath('alice', 'r1'),
      'accounts/a1/lists/l1/sublists/s1/receipts/alice/r1',
    );
    const walletRoot = ReceiptScope.walletRoot();
    expect(
      walletRoot.imagePath('alice', 'r1'),
      'users/alice/wallets/personal/receipts/alice/r1',
    );
  });
}
