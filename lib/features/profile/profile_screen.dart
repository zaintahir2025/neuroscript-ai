// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/profile/profile_screen.dart
//
// Profile and account hub: account sign in/out, profile details, sync, safety
// and app settings. Guest use stays fully available without an account.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/section_header.dart';
import '../../services/auth_service.dart';
import '../common/study_nav.dart';
import '../providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _syncing = false;
  bool _deleting = false;
  String? _status;
  DateTime? _lastSync;

  @override
  void initState() {
    super.initState();
    _loadLastSync();
  }

  Future<void> _loadLastSync() async {
    final owner = ref.read(dataOwnerProvider);
    if (owner == 'local') return;
    final at = await ref.read(syncServiceProvider).lastSuccessfulSync(owner);
    if (mounted) setState(() => _lastSync = at);
  }

  String _formatTime(DateTime at) {
    final local = at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
  }

  Future<void> _sync() async {
    if (_syncing) return;
    final owner = ref.read(dataOwnerProvider);
    if (owner == 'local') return;
    setState(() {
      _syncing = true;
      _status = null;
    });
    try {
      final result = await ref.read(syncServiceProvider).syncAll(owner);
      final at = await ref.read(syncServiceProvider).lastSuccessfulSync(owner);
      if (!mounted) return;
      setState(() {
        _status = result.message;
        _lastSync = at ?? _lastSync;
      });
      ref.invalidate(accountProfileProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(studySetsProvider);
      ref.invalidate(chatSessionsProvider);
      await ref
          .read(accessibilityPreferencesProvider.notifier)
          .reloadFromStorage();
    } on Object {
      if (mounted) {
        setState(
          () =>
              _status = 'Could not sync. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authServiceProvider).signOut();
      ref.invalidate(accountProfileProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(studySetsProvider);
      ref.invalidate(chatSessionsProvider);
      if (mounted) {
        setState(
          () => _status = 'Signed out. Your local guest data is separate.',
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _status = 'Could not sign out. Try again.');
      }
    }
  }

  Future<void> _deleteAccount() async {
    if (_deleting) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete your account?'),
        content: const Text(
          'This permanently deletes your sign-in account and your synced data (profile, notes, study sets and synced chats). Your local data on this device for this account is also removed. You cannot undo this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep my account'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final owner = ref.read(dataOwnerProvider);
    setState(() {
      _deleting = true;
      _status = null;
    });
    try {
      await ref.read(authServiceProvider).deleteAccount();
      await ref.read(appDatabaseProvider).clearOwnerData(owner);
      ref.invalidate(accountProfileProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(studySetsProvider);
      ref.invalidate(chatSessionsProvider);
      if (!mounted) return;
      setState(() => _status = 'Account deleted.');
      context.go('/home');
    } on Object catch (error) {
      if (mounted) {
        setState(() => _status = AuthService.friendlyError(error));
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _sendPasswordReset(String email) async {
    try {
      await ref.read(authServiceProvider).resetPassword(email);
      if (mounted) {
        setState(
          () =>
              _status = 'If this email has an account, a reset link was sent.',
        );
      }
    } on Object catch (error) {
      if (mounted) setState(() => _status = AuthService.friendlyError(error));
    }
  }

  Future<void> _changeEmail(String currentEmail) async {
    final controller = TextEditingController();
    final newEmail = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Change email'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Current email: $currentEmail'),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'New email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Send change'),
          ),
        ],
      ),
    );
    if (newEmail == null) return;
    final error = ref.read(authServiceProvider).validateEmail(newEmail);
    if (error != null) {
      setState(() => _status = error);
      return;
    }
    try {
      await ref.read(authServiceProvider).updateEmail(newEmail);
      if (mounted) {
        setState(
          () => _status = 'Email change requested. Check your inbox to confirm the new address.',
        );
      }
    } on Object catch (e) {
      if (mounted) setState(() => _status = AuthService.friendlyError(e));
    }
  }

  void _openSecurity(String email) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Account security',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.lock_reset),
              title: const Text('Send password reset email'),
              subtitle: Text(email),
              onTap: () {
                Navigator.pop(ctx);
                _sendPasswordReset(email);
              },
            ),
            ListTile(
              leading: const Icon(Icons.alternate_email),
              title: const Text('Change email address'),
              onTap: () {
                Navigator.pop(ctx);
                _changeEmail(email);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final userId = ref.watch(currentUserIdProvider);
    final profile = ref.watch(accountProfileProvider).asData?.value;
    final signedIn = userId != null;
    final name = profile?.displayName.trim() ?? '';
    final email = profile?.email.trim().isNotEmpty == true
        ? profile!.email.trim()
        : (signedIn
              ? ref.read(authServiceProvider).currentUser?.email ?? ''
              : '');
    final initials = _initials(name.isNotEmpty ? name : email);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: const StudyNavBar(index: 3),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: scheme.primary,
                          child: Text(
                            initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.isEmpty
                                    ? (signedIn ? 'Signed in' : 'Guest learner')
                                    : name,
                                style: theme.textTheme.titleLarge,
                              ),
                              if (signedIn && email.isNotEmpty)
                                Text(email, style: theme.textTheme.bodySmall),
                              if (!signedIn) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'No account needed. Your data stays on this device.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!signedIn) ...[
                  const SectionHeader(title: 'Account (optional)'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Sign in to back up your profile, notes, study sets and chats to your other compatible devices.',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'You can keep using the app offline as a guest. Guest data and account data are kept separate on this device.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                onPressed: () => context.push('/login'),
                                child: const Text('Sign in'),
                              ),
                              OutlinedButton(
                                onPressed: () => context.push('/signup'),
                                child: const Text('Create account'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  const SectionHeader(title: 'Sync'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Sync sends your local changes and brings in changes from your other devices. It also runs in the background after changes and when you return to the app. Conflicts keep the newest saved version. Chat history syncs only if you turn it on in Settings.',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _lastSync == null
                                ? 'Last successful sync: not yet'
                                : 'Last successful sync: ${_formatTime(_lastSync!)}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _syncing ? null : _sync,
                            icon: _syncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.sync),
                            label: Text(_syncing ? 'Syncing…' : 'Sync now'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_status != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(_status!, style: theme.textTheme.bodyMedium),
                  ),
                ],
                const SizedBox(height: 14),
                const SectionHeader(title: 'Your learning profile'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.badge_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Name'),
                        subtitle: Text(name.isEmpty ? 'Not set' : name),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.school_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Education level'),
                        subtitle: Text(
                          profile?.educationLevel.trim().isNotEmpty == true
                              ? profile!.educationLevel
                              : 'Not set',
                        ),
                      ),
                      if (profile?.subjects.isNotEmpty == true) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            Icons.menu_book_outlined,
                            color: scheme.primary,
                          ),
                          title: const Text('Subjects'),
                          subtitle: Text(profile!.subjects.join(', ')),
                        ),
                      ],
                      if (profile?.learningGoals.trim().isNotEmpty == true) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            Icons.flag_outlined,
                            color: scheme.primary,
                          ),
                          title: const Text('Learning goals'),
                          subtitle: Text(profile!.learningGoals),
                        ),
                      ],
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.edit_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Edit profile'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/profile/edit'),
                      ),
                    ],
                  ),
                ),
                if (signedIn) ...[
                  const SizedBox(height: 14),
                  const SectionHeader(title: 'Account management'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.lock_outline,
                            color: scheme.primary,
                          ),
                          title: const Text('Account security'),
                          subtitle: const Text(
                            'Change password with a reset email, or change email',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _openSecurity(email),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(Icons.logout, color: scheme.primary),
                          title: const Text('Sign out'),
                          onTap: _signOut,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            Icons.delete_forever,
                            color: scheme.error,
                          ),
                          title: Text(
                            'Delete account',
                            style: TextStyle(color: scheme.error),
                          ),
                          subtitle: const Text(
                            'Removes your account and synced data',
                          ),
                          onTap: _deleting ? null : _deleteAccount,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const SectionHeader(title: 'App'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.tune, color: scheme.primary),
                        title: const Text('Settings'),
                        subtitle: const Text(
                          'Reading comfort, reply language, AI setup, offline model',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/settings'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.collections_bookmark_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Study Library'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/library'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _initials(String value) {
    final words = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'L';
    if (words.length == 1) return words.first[0].toUpperCase();
    return '${words.first[0]}${words.last[0]}'.toUpperCase();
  }
}
