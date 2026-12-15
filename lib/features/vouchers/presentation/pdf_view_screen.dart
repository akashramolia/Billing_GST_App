import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

/// Shows a downloaded PDF with built-in print and share actions.
class PdfViewScreen extends StatelessWidget {
  const PdfViewScreen({super.key, required this.file, required this.title, this.shareText});
  final File file;
  final String title;
  final String? shareText;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfPreview(
        build: (_) => file.readAsBytes(),
        pdfFileName: file.uri.pathSegments.last,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
      ),
    );
  }
}
