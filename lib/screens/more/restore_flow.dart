import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/sales_providers.dart';
import '../../services/backup_service.dart';
import '../auth/splash_screen.dart';

final backupServiceProvider = Provider((_) => BackupService());

/// Confirm -> pick a backup (.db) file -> restore -> back to the start screen.
/// [newPhone] changes the wording for someone restoring on a fresh install.
/// Returns true when the data was restored.
Future<bool> runRestoreFlow(BuildContext context, WidgetRef ref, {bool newPhone = false}) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(newPhone ? 'Restore my data' : 'Restore from backup?'),
      content: Text(newPhone
          ? 'Choose the backup file you saved earlier (it ends in .db). '
              'Your products, customers, sales and users will come back, and you log in '
              'with your old email and password.'
          : 'This REPLACES everything on this phone (products, sales, customers, users) '
              'with the data in the backup file.\n\n'
              'Your current data is first saved in a safety copy. You will need to log in again.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Choose file…',
                style: TextStyle(color: newPhone ? Brand.purple : Brand.danger))),
      ],
    ),
  );
  if (sure != true || !context.mounted) return false;

  final picked = await FilePicker.pickFile(dialogTitle: 'Choose a backup (.db) file');
  if (picked == null || !context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  try {
    final path = picked.path;
    if (path == null) throw const BackupException('Could not read that file.');
    await ref.read(backupServiceProvider).restore(File(path));
    ref.read(currentUserProvider.notifier).state = null;
    ref.read(cartProvider.notifier).clear();
    refreshInventory(ref);
    if (!context.mounted) return true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Data restored'),
        content: const Text('Please log in with your email and password.'),
        actions: [
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK')),
        ],
      ),
    );
    navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SplashScreen()), (_) => false);
    return true;
  } on BackupException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Restore failed: $e')));
  }
  return false;
}
