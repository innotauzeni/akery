import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/inputs.dart';

final _usersProvider = FutureProvider.autoDispose<List<AppUser>>(
    (ref) => ref.watch(authServiceProvider).users());

/// Owner-only: add front-office staff, reset passwords, switch access on/off.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(_usersProvider);
    final me = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Staff & access')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addStaff(context, ref),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add staff'),
      ),
      body: ContentWidth(
        child: users.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (list) => ListView(
            padding: EdgeInsets.fromLTRB(
                context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
            children: [
              Card(
                color: Brand.purple.withValues(alpha: 0.06),
                child: Padding(
                  padding: EdgeInsets.all(context.gapMd),
                  child: const Text(
                      'Staff can log in and sell products. They cannot see costs, '
                      'change stock, manage users or open reports.'),
                ),
              ),
              SizedBox(height: context.gapMd),
              for (final u in list) ...[
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: u.isOwner ? Brand.purple : Brand.gold,
                      child: Icon(u.isOwner ? Icons.shield_outlined : Icons.person_outline,
                          color: u.isOwner ? Brand.gold : Brand.deepPurple),
                    ),
                    title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${u.username == null ? '' : '@${u.username}  '}${u.email}\n'
                        '${u.isOwner ? 'Owner' : 'Staff'}'
                        '${u.active ? '' : ' • Disabled'}'),
                    isThreeLine: true,
                    trailing: u.isOwner || u.id == me?.id
                        ? null
                        : PopupMenuButton<String>(
                            onSelected: (v) async {
                              final auth = ref.read(authServiceProvider);
                              if (v == 'toggle') {
                                await auth.setActive(u.id!, !u.active);
                                ref.invalidate(_usersProvider);
                              } else {
                                await _resetPassword(context, ref, u);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                  value: 'toggle',
                                  child: Text(u.active ? 'Disable access' : 'Enable access')),
                              const PopupMenuItem(value: 'reset', child: Text('Reset password')),
                            ],
                          ),
                  ),
                ),
                SizedBox(height: context.gapSm),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addStaff(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final username = TextEditingController();
    final email = TextEditingController();
    final pass = TextEditingController();
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add staff member'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              SizedBox(height: ctx.gapMd),
              TextFormField(
                controller: username,
                autocorrect: false,
                decoration: const InputDecoration(
                    labelText: 'Username (short, optional)', hintText: 'e.g. grace'),
                validator: (v) => AuthService.usernameError(v, required: false),
              ),
              SizedBox(height: ctx.gapMd),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Enter a valid email',
              ),
              SizedBox(height: ctx.gapMd),
              TextFormField(
                controller: pass,
                decoration: const InputDecoration(labelText: 'Password (min 6)'),
                validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Add')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref
            .read(authServiceProvider)
            .addStaff(
                name: name.text, email: email.text, password: pass.text, username: username.text);
        ref.invalidate(_usersProvider);
      } on StateError catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    disposeAfterRoute([name, username, email, pass]);
  }

  Future<void> _resetPassword(BuildContext context, WidgetRef ref, AppUser u) async {
    final pass = TextEditingController();
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New password for ${u.name}'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: pass,
            decoration: const InputDecoration(labelText: 'New password (min 6)'),
            validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(authServiceProvider).resetPassword(u.id!, pass.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Password changed')));
      }
    }
    disposeAfterRoute([pass]);
  }
}
