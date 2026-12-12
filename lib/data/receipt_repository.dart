part of 'app_repository.dart';

class ReceiptStorageException implements Exception {
  const ReceiptStorageException(this.code);
  final String code;
}

extension ReceiptRepository on AppRepository {
  DocumentReference<Map<String, dynamic>> _receiptList(ReceiptScope scope) =>
      _db.doc(scope.listPath(uid));

  Stream<List<ListReceipt>> watchReceipts(ReceiptScope scope,
      {required bool isAccountOwner}) {
    Query<Map<String, dynamic>> query =
        _receiptList(scope).collection('receipts');
    if (!scope.isWallet && !isAccountOwner) {
      query = query.where('createdByUid', isEqualTo: uid);
    }
    return query.snapshots().map((snapshot) => snapshot.docs
        .where((doc) => doc.data()['status'] == 'ready')
        .map((doc) => ListReceiptMapper.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  String newReceiptId(ReceiptScope scope) =>
      _receiptList(scope).collection('receipts').doc().id;

  Future<void> saveReceipt({
    required ReceiptScope scope,
    required String receiptId,
    required Uint8List bytes,
    required String name,
    void Function(double progress)? onProgress,
  }) async {
    final uploader = uid;
    final contentType = ReceiptCaptureService.contentType(bytes);
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || trimmedName.length > 120) {
      throw const FormatException('اسم الفاتورة مطلوب وبحد أقصى 120 حرفًا');
    }
    final listRef = _receiptList(scope);
    final list = await listRef
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 15));
    if (!list.exists) throw const FormatException('هذه القائمة لم تعد موجودة');
    final metadata = listRef.collection('receipts').doc(receiptId);
    final receiptData = <String, dynamic>{
      'createdByUid': uploader,
      'name': trimmedName,
      'contentType': contentType,
      'size': bytes.length,
      'createdAt': Timestamp.now(),
      'status': 'uploading',
    };
    await metadata.set(receiptData).timeout(const Duration(seconds: 20));
    try {
      await _uploadReceiptImage(
        path: scope.imagePath(uploader, receiptId),
        bytes: bytes,
        contentType: contentType,
        onProgress: onProgress,
      );
    } catch (error) {
      if (error is ReceiptStorageException || error is TimeoutException) {
        rethrow;
      }
      throw const ReceiptStorageException('unavailable');
    }
    if (currentUser?.uid != uploader) {
      throw const FormatException('تغير المستخدم؛ أعد تسجيل الدخول');
    }
    await metadata
        .update({'status': 'ready'}).timeout(const Duration(seconds: 20));
  }

  Future<Uint8List> readReceipt(ReceiptScope scope, ListReceipt receipt) async {
    final user = uid;
    final path = scope.isWallet
        ? '${scope.listPath(user)}/receipts/${receipt.createdByUid}/${receipt.id}'
        : scope.imagePath(receipt.createdByUid, receipt.id);
    final response = await http
        .get(
          Uri.parse(SupabaseConfig.receiptsEndpoint),
          headers: await _headers(path),
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 200) return response.bodyBytes;
    _throwStorageError(response.statusCode);
  }

  Future<void> deleteReceipt(ReceiptScope scope, ListReceipt receipt) async {
    final listRef = _receiptList(scope);
    final path =
        '${scope.listPath(uid)}/receipts/${receipt.createdByUid}/${receipt.id}';
    final response = await http
        .delete(
          Uri.parse(SupabaseConfig.receiptsEndpoint),
          headers: await _headers(path),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200 && response.statusCode != 404) {
      _throwStorageError(response.statusCode);
    }
    await listRef
        .collection('receipts')
        .doc(receipt.id)
        .delete()
        .timeout(const Duration(seconds: 20));
  }

  Future<void> _deleteListReceipts(ReceiptScope scope) async {
    final snapshot = await _receiptList(scope).collection('receipts').get();
    for (final doc in snapshot.docs) {
      await deleteReceipt(scope, ListReceiptMapper.fromMap(doc.id, doc.data()));
    }
  }

  Future<Map<String, String>> _headers(
    String path, {
    String? contentType,
  }) async {
    final token = await currentUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ReceiptStorageException('unauthorized');
    }
    return {
      'Authorization': 'Bearer $token',
      'apikey': SupabaseConfig.publishableKey,
      'x-receipt-path': path,
      if (contentType != null) 'Content-Type': contentType,
    };
  }

  Future<void> _uploadReceiptImage({
    required String path,
    required Uint8List bytes,
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final client = http.Client();
    try {
      final request = http.StreamedRequest(
        'POST',
        Uri.parse(SupabaseConfig.receiptsEndpoint),
      );
      request.headers.addAll(await _headers(path, contentType: contentType));
      request.contentLength = bytes.length;
      final responseFuture = client.send(request);
      const chunkSize = 64 * 1024;
      for (var offset = 0; offset < bytes.length; offset += chunkSize) {
        final end = offset + chunkSize < bytes.length
            ? offset + chunkSize
            : bytes.length;
        request.sink.add(bytes.sublist(offset, end));
        onProgress?.call(end / bytes.length);
      }
      await request.sink.close();
      final response =
          await responseFuture.timeout(const Duration(seconds: 60));
      await response.stream.drain<void>();
      if (response.statusCode != 200) {
        _throwStorageError(response.statusCode);
      }
    } finally {
      client.close();
    }
  }

  Never _throwStorageError(int statusCode) {
    if (statusCode == 401 || statusCode == 403) {
      throw const ReceiptStorageException('unauthorized');
    }
    if (statusCode == 404) {
      throw const ReceiptStorageException('not-found');
    }
    if (statusCode == 413 || statusCode == 415) {
      throw const ReceiptStorageException('invalid-image');
    }
    throw const ReceiptStorageException('unavailable');
  }
}
