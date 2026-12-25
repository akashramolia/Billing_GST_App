import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../network/api_client.dart';

/// Downloads server-generated PDF/XLSX files, then previews, prints or shares them.
class FileService {
  FileService(this._api);
  final ApiClient _api;

  static const _folder = 'aristo_exports';

  Future<Directory> _dir() async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/$_folder');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static String safeName(String name) =>
      name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_').replaceAll(RegExp(r'_+'), '_');

  /// Downloads [path] (API path) with [query] into a temp file named [fileName].
  Future<File> download(String path, String fileName, {Map<String, dynamic>? query, Duration? receiveTimeout}) async {
    final dir = await _dir();
    final file = File('${dir.path}/${safeName(fileName)}');
    await _api.download(path, file.path, query: query, receiveTimeout: receiveTimeout);
    return file;
  }

  /// The same for a file the server makes from a request body.
  Future<File> downloadPost(String path, String fileName, {required Object data}) async {
    final file = File('${(await _dir()).path}/${safeName(fileName)}');
    await _api.download(path, file.path, method: 'POST', data: data);
    return file;
  }

  Future<void> printPdf(File file, {String? name}) async {
    final bytes = await file.readAsBytes();
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: name ?? file.uri.pathSegments.last);
  }

  /// Opens the system share sheet (WhatsApp, email, Drive...).
  Future<void> share(File file, {String? text, String? subject}) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: text, subject: subject));
  }

  /// Opens the system "save as" screen so the user picks where [file] goes (Downloads, Drive...).
  /// Returns false when they cancel.
  Future<bool> saveToDevice(File file, {String mimeType = 'application/octet-stream'}) async {
    final uri = await FilePicker.saveFile(
      fileName: file.uri.pathSegments.last,
      bytes: await file.readAsBytes(),
      mimeType: mimeType,
    );
    return uri != null;
  }

  Future<void> shareText(String text) async {
    await SharePlus.instance.share(ShareParams(text: text));
  }

  /// Deletes temp exports (on logout and for files older than 24 h at startup).
  Future<void> clearTemp({Duration? olderThan}) async {
    try {
      final dir = await _dir();
      final now = DateTime.now();
      for (final f in dir.listSync()) {
        if (olderThan == null || now.difference(f.statSync().modified) > olderThan) {
          f.deleteSync(recursive: true);
        }
      }
    } catch (_) {}
  }
}

final fileServiceProvider = Provider<FileService>((ref) => FileService(ref.watch(apiClientProvider)));
