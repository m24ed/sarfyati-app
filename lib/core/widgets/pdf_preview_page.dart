import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

class AppPdfPreviewPage extends StatelessWidget {
  const AppPdfPreviewPage({
    super.key,
    required this.title,
    required this.bytes,
    required this.filename,
  });

  final String title;
  final Uint8List bytes;
  final String filename;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: PdfPreview(
          build: (_) async => bytes,
          pdfFileName: filename,
          allowSharing: true,
          allowPrinting: true,
          canChangeOrientation: false,
          canChangePageFormat: false,
          canDebug: false,
        ),
      );
}
