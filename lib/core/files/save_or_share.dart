import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/states.dart';
import 'file_service.dart';

/// Bottom sheet for a downloaded data file: save it on the phone or share it.
Future<void> saveOrShareFile(
  BuildContext context,
  WidgetRef ref,
  File file, {
  required String title,
  required String mimeType,
  required String subject,
}) async {
  final files = ref.read(fileServiceProvider);
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(title), subtitle: Text(file.uri.pathSegments.last)),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Save to phone'),
            onTap: () => Navigator.pop(c, 'save'),
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Share (email, WhatsApp, Drive...)'),
            onTap: () => Navigator.pop(c, 'share'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  try {
    if (choice == 'save') {
      final saved = await files.saveToDevice(file, mimeType: mimeType);
      if (saved && context.mounted) showSnack(context, 'Saved ${file.uri.pathSegments.last}');
    } else if (choice == 'share') {
      await files.share(file, subject: subject);
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}
