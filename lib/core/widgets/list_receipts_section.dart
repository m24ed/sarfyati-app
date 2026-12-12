import 'package:solar_icons/solar_icons.dart';
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../models/list_receipt.dart';
import '../services/receipt_capture_service.dart';
import '../../data/app_repository.dart';
import 'ui_kit.dart';

String receiptError(Object error) {
  if (error is FormatException) return error.message;
  if (error is TimeoutException) {
    return 'انتهت مهلة الاتصال. تحقق من الإنترنت ثم أعد المحاولة؛ قد يكتمل الحفظ المعلق.';
  }
  if (error is ReceiptStorageException) {
    if (error.code == 'unauthorized') {
      return 'لا تتوفر صلاحية الوصول للفواتير. تحقق من صلاحيات القائمة ثم أعد تسجيل الدخول.';
    }
    if (error.code == 'not-found') return 'لم تعد صورة الفاتورة موجودة.';
    if (error.code == 'invalid-image') {
      return 'صورة الفاتورة غير مدعومة أو يتجاوز حجمها 10 ميغابايت.';
    }
    return 'تعذر الاتصال بتخزين الفواتير. تحقق من الإنترنت ثم أعد المحاولة.';
  }
  if (error is FirebaseException) {
    if (error.code == 'unauthorized' || error.code == 'permission-denied') {
      return 'لا تتوفر صلاحية الوصول للفواتير. تحقق من صلاحيات القائمة وإعداد التخزين.';
    }
    return 'تعذر الاتصال بتخزين الفواتير. تحقق من الإنترنت ثم أعد المحاولة.';
  }
  if (error is PlatformException) {
    return 'تعذر فتح الماسح أو الصور. حدّث خدمات Google Play أو اختر صورة من المعرض.';
  }
  return 'تعذر إكمال العملية. أعد المحاولة.';
}

class ListReceiptsSection extends StatefulWidget {
  const ListReceiptsSection({
    super.key,
    required this.scope,
    required this.isAccountOwner,
    this.showActions = true,
    this.title = 'فواتير القائمة',
    this.onBusyChanged,
  });
  final ReceiptScope scope;
  final bool isAccountOwner;
  final bool showActions;
  final String title;
  final ValueChanged<bool>? onBusyChanged;

  @override
  State<ListReceiptsSection> createState() => ListReceiptsSectionState();
}

class ListReceiptsSectionState extends State<ListReceiptsSection> {
  final _repository = Get.find<AppRepository>();
  late Stream<List<ListReceipt>> _receipts;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recover());
  }

  String get _scopeKey => widget.scope.listPath(_repository.uid);

  Future<void> _recover() async {
    if (!mounted ||
        defaultTargetPlatform != TargetPlatform.android ||
        _capturing) {
      return;
    }
    setState(() => _capturing = true);
    widget.onBusyChanged?.call(true);
    try {
      final bytes = await ReceiptCaptureService().recover(_scopeKey);
      if (bytes != null && mounted) await _review(bytes);
    } catch (error) {
      if (mounted) showFailure(receiptError(error));
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
        widget.onBusyChanged?.call(false);
      }
    }
  }

  Future<void> _review(Uint8List bytes) async {
    ReceiptCaptureService.contentType(bytes);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ReceiptReviewPage(
        bytes: bytes,
        scope: widget.scope,
        receiptId: _repository.newReceiptId(widget.scope),
        repository: _repository,
      ),
    ));
  }

  void _subscribe() {
    _receipts = _repository.watchReceipts(
      widget.scope,
      isAccountOwner: widget.isAccountOwner,
    );
  }

  @override
  void didUpdateWidget(ListReceiptsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope.listId != widget.scope.listId ||
        oldWidget.scope.accountId != widget.scope.accountId ||
        oldWidget.isAccountOwner != widget.isAccountOwner) {
      _subscribe();
      WidgetsBinding.instance.addPostFrameCallback((_) => _recover());
    }
  }

  Future<void> capture(bool scan) async {
    if (_capturing) return;
    setState(() => _capturing = true);
    widget.onBusyChanged?.call(true);
    try {
      final bytes = await ReceiptCaptureService()
          .capture(scan: scan, scopeKey: _scopeKey);
      if (bytes == null || !mounted) return;
      await _review(bytes);
    } catch (error) {
      if (mounted) showFailure(receiptError(error));
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
        widget.onBusyChanged?.call(false);
      }
    }
  }

  Future<void> _delete(ListReceipt receipt) async {
    final approved = await confirmAction(
      title: 'حذف صورة الفاتورة؟',
      message: 'سيتم حذف «${receipt.name}» من القائمة.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!approved) return;
    try {
      await _repository.deleteReceipt(widget.scope, receipt);
      if (mounted) showSuccess('تم حذف الفاتورة');
    } catch (error) {
      if (mounted) showFailure(receiptError(error));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(widget.title),
          const SizedBox(height: 8),
          if (widget.showActions)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: _capturing ? null : () => capture(false),
                  icon: const Icon(SolarIconsOutline.galleryAdd),
                  label: const Text('إضافة صورة'),
                ),
                OutlinedButton.icon(
                  onPressed: _capturing ||
                          defaultTargetPlatform != TargetPlatform.android
                      ? null
                      : () => capture(true),
                  icon: const Icon(SolarIconsOutline.scanner),
                  label: const Text('مسح فاتورة'),
                ),
              ],
            ),
          if (_capturing) const LinearProgressIndicator(),
          StreamBuilder<List<ListReceipt>>(
            stream: _receipts,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(receiptError(snapshot.error!));
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: LinearProgressIndicator(),
                );
              }
              final receipts = snapshot.data!;
              if (receipts.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('أرفق صورة الفاتورة أو امسحها بالكاميرا.'),
                );
              }
              return Column(
                children: receipts
                    .map((receipt) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(SolarIconsOutline.billList),
                          title: Text(receipt.name),
                          subtitle: const Text('اضغط لعرض صورة الفاتورة'),
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute<void>(
                            builder: (_) => _ReceiptImagePage(
                              receipt: receipt,
                              scope: widget.scope,
                              repository: _repository,
                            ),
                          )),
                          trailing: IconButton(
                            tooltip: 'حذف الفاتورة',
                            icon: const Icon(
                                SolarIconsOutline.trashBinMinimalistic),
                            onPressed: () => _delete(receipt),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      );
}

class _ReceiptReviewPage extends StatefulWidget {
  const _ReceiptReviewPage({
    required this.bytes,
    required this.scope,
    required this.receiptId,
    required this.repository,
  });
  final Uint8List bytes;
  final ReceiptScope scope;
  final String receiptId;
  final AppRepository repository;

  @override
  State<_ReceiptReviewPage> createState() => _ReceiptReviewPageState();
}

class _ReceiptReviewPageState extends State<_ReceiptReviewPage> {
  final _name = TextEditingController(text: 'فاتورة');
  bool _saving = false;
  double _progress = 0;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _progress = 0;
    });
    try {
      await widget.repository.saveReceipt(
        scope: widget.scope,
        receiptId: widget.receiptId,
        bytes: widget.bytes,
        name: _name.text,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop();
      showSuccess('تم حفظ صورة الفاتورة');
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = receiptError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: Scaffold(
          appBar: AppBar(title: const Text('معاينة الفاتورة')),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                    child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5,
                  child: Center(
                      child: Image.memory(widget.bytes, fit: BoxFit.contain)),
                )),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: _name,
                        enabled: !_saving,
                        maxLength: 120,
                        decoration:
                            const InputDecoration(labelText: 'اسم الفاتورة'),
                      ),
                      const Text('يتطلب حفظ الصورة اتصالًا بالإنترنت.'),
                      if (_error != null)
                        Text(_error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      if (_saving) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                            value: _progress < 1 ? _progress : null),
                        Text(_progress < 1
                            ? 'جارٍ رفع الصورة…'
                            : 'جارٍ تأكيد الحفظ…'),
                      ],
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: const Icon(SolarIconsOutline.diskette),
                          label: Text(_error == null
                              ? 'حفظ الفاتورة في القائمة'
                              : 'إعادة محاولة الحفظ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ReceiptImagePage extends StatefulWidget {
  const _ReceiptImagePage({
    required this.receipt,
    required this.scope,
    required this.repository,
  });
  final ListReceipt receipt;
  final ReceiptScope scope;
  final AppRepository repository;

  @override
  State<_ReceiptImagePage> createState() => _ReceiptImagePageState();
}

class _ReceiptImagePageState extends State<_ReceiptImagePage> {
  late Future<Uint8List> _image;
  @override
  void initState() {
    super.initState();
    _image = widget.repository.readReceipt(widget.scope, widget.receipt);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.receipt.name)),
        body: FutureBuilder<Uint8List>(
          future: _image,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                  child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(receiptError(snapshot.error!)),
                  TextButton(
                    onPressed: () => setState(() {
                      _image = widget.repository
                          .readReceipt(widget.scope, widget.receipt);
                    }),
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return InteractiveViewer(
              minScale: 0.5,
              maxScale: 5,
              child: Center(
                  child: Image.memory(snapshot.data!, fit: BoxFit.contain)),
            );
          },
        ),
      );
}
