import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReceiptCaptureService {
  static const maxBytes = 10 * 1024 * 1024;

  static String contentType(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException(
          'حجم الصورة يجب أن يكون أقل من أو يساوي 10 ميغابايت');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= png.length &&
        List.generate(png.length, (i) => bytes[i] == png[i]).every((v) => v)) {
      return 'image/png';
    }
    throw const FormatException('اختر صورة فاتورة بصيغة JPG أو PNG');
  }

  static const _pendingPickerKey = 'pending_receipt_picker_scope';

  Future<Uint8List?> recover(String scopeKey) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getString(_pendingPickerKey) != scopeKey) return null;
    final result = await ImagePicker().retrieveLostData();
    await preferences.remove(_pendingPickerKey);
    if (result.exception != null) throw result.exception!;
    final files = result.files;
    if (files == null || files.isEmpty) return null;
    if (await files.first.length() > maxBytes) {
      throw const FormatException('الصورة كبيرة؛ الحد الأقصى 10 ميغابايت');
    }
    return files.first.readAsBytes();
  }

  Future<Uint8List?> capture(
      {required bool scan, required String scopeKey}) async {
    if (!scan) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_pendingPickerKey, scopeKey);
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 3200,
        imageQuality: 88,
        requestFullMetadata: false,
      );
      await preferences.remove(_pendingPickerKey);
      if (file == null) return null;
      if (await file.length() > maxBytes) {
        throw const FormatException('الصورة كبيرة؛ الحد الأقصى 10 ميغابايت');
      }
      return await file.readAsBytes();
    }
    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg},
        mode: ScannerMode.full,
        pageLimit: 1,
        isGalleryImport: true,
      ),
    );
    try {
      final result = await scanner.scanDocument();
      final images = result.images;
      if (images == null || images.isEmpty) return null;
      final path = images.first;
      final file =
          File(path.startsWith('file:') ? Uri.parse(path).toFilePath() : path);
      if (await file.length() > maxBytes) {
        throw const FormatException('الصورة كبيرة؛ أعد المسح بدقة أقل');
      }
      return await file.readAsBytes();
    } on PlatformException catch (error) {
      if (error.code.toLowerCase().contains('cancel') ||
          (error.message ?? '').toLowerCase().contains('cancel')) {
        return null;
      }
      rethrow;
    } finally {
      await scanner.close();
    }
  }
}
