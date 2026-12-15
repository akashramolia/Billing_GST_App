import 'dart:io';

import 'package:file_picker/file_picker.dart';

/// Lets the user pick one local file with one of [extensions]; null if cancelled.
Future<File?> pickLocalFile(List<String> extensions) async {
  final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
  final path = picked?.path;
  return path == null ? null : File(path);
}
