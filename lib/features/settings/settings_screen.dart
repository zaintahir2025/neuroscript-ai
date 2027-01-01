// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/settings/settings_screen.dart
//
// Profile preset, reading comfort settings, cloud AI consent and personal key,
// offline model manager, diagnostics and data reset.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/models/profile_type.dart';
import '../../core/models/reply_language.dart';
import '../../core/widgets/section_header.dart';
import '../../services/ai_orchestration.dart';
import '../../services/ai_settings_service.dart';
import '../providers.dart';
import 'offline_ai_card.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _keyController = TextEditingController();
  bool _obscureKey = true;
  bool _savingKey = false;
  String? _keyMessage;
  bool _keyMessageIsError = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete all local data?'),
        content: const Text(
          'This deletes every saved chat and your preferences on this device. You cannot undo this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep my data'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(appDatabaseProvider).clearAllData();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not clear all data. Please try again.'),
          ),
        );
      }
      return;
    }
    ref.invalidate(appDatabaseProvider);
    ref.invalidate(accessibilityPreferencesProvider);
    ref.invalidate(activeProfileProvider);
    ref.invalidate(chatSessionsProvider);
    if (mounted) context.go('/splash');
  }

  Future<void> _saveKey() async {
    setState(() {
      _savingKey = true;
      _keyMessage = null;
      _keyMessageIsError = false;
    });
    try {
      await ref.read(aiSettingsServiceProvider).saveApiKey(_keyController.text);
      _keyController.clear();
      if (!mounted) return;
      setState(() {
        _keyMessage = 'Key saved in this device’s secure storage. It is not in the app file.';
      });
      ref.invalidate(aiSettingsProvider);
      ref.invalidate(aiChatServiceProvider);
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _keyMessage = error.message;
        _keyMessageIsError = true;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _keyMessage = 'Could not save the key on this device. Try again.';
        _keyMessageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _savingKey = false);
    }
  }

  Future<void> _clearKey() async {
    try {
      final service = ref.read(aiSettingsServiceProvider);
      await service.clearApiKey();
      await service.setCloudConsent(false);
      if (!mounted) return;
      setState(() {
        _keyMessage = 'The saved key was removed from this device.';
        _keyMessageIsError = false;
      });
      ref.invalidate(aiSettingsProvider);
      ref.invalidate(aiChatServiceProvider);
    } on Object {
      if (!mounted) return;
      setState(() {
        _keyMessage = 'Could not remove the saved key. Try again.';
        _keyMessageIsError = true;
      });
    }
  }

  Future<void> _applyConsent(bool allowed) async {
    final service = ref.read(aiSettingsServiceProvider);
    await service.setCloudConsent(allowed);
    if (!mounted) return;
    ref.invalidate(aiSettingsProvider);
    ref.invalidate(aiChatServiceProvider);
  }

  Future<void> _toggleConsent(bool allowed) async {
    if (!allowed) {
      await _applyConsent(false);
      return;
    }
    final config = ref.read(appConfigProvider);
    final settings = ref.read(aiSettingsProvider).value;
    final hasEdge =
        config.edgeEnabled && ref.read(edgeAccessTokenProvider) != null;
    final hasProvider = hasEdge || (settings?.hasApiKey ?? false);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Allow cloud AI?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'When cloud AI is on, your message text, recent chat turns and attached note text are sent to Google Gemini (directly, or through the approved Supabase Edge Function when you are signed in).',
            ),
            const SizedBox(height: 10),
            const Text(
              'Photos, PDF files, your profile choice and chats stored on this device are not uploaded. Do not send private details.',
            ),
            const SizedBox(height: 10),
            Text(
              hasProvider
                  ? 'You can turn cloud AI off at any time. Offline-only stops all cloud calls.'
                  : 'Sign in to use cloud AI through the Supabase Edge Function, or add your own Gemini key below. You can also keep using the offline options.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep cloud off'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Allow cloud AI'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _applyConsent(true);
  }

  Future<void> _toggleOfflineOnly(bool offlineOnly) async {
    final service = ref.read(aiSettingsServiceProvider);
    await service.setOfflineOnly(offlineOnly);
    if (!mounted) return;
    ref.invalidate(aiSettingsProvider);
    ref.invalidate(aiChatServiceProvider);
  }

  Future<void> _resetAiStatus() async {
    try {
      final service = await ref.read(aiChatServiceProvider.future);
      service.resetProviderState();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('AI status cleared. The next message can try Gemini.'),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not clear AI status.')),
      );
    }
  }

  void _showPrivacy() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Privacy'),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Chat history and preferences are stored only on this device '
              'in an encrypted local database.',
            ),
            SizedBox(height: 10),
            Text(
              'Photos and PDFs are read on this device. Raw photo files are '
              'not stored in the chat. Only the text you attach is saved with '
              'the message.',
            ),
            SizedBox(height: 10),
            Text(
              'Cloud AI is off until you allow it. When allowed, your message '
              'text, recent chat turns and attached note text go to Gemini '
              '(directly or through the configured server). Your profile '
              'choice and raw files stay on this device.',
            ),
            SizedBox(height: 10),
            Text(
              'Gemini API terms allow use only by adults aged 18 or older and '
              'not in apps likely used by people under 18. Release builds '
              'keep cloud AI off. The on-device model and rule-based coach '
              'work without cloud AI.',
            ),
            SizedBox(height: 10),
            Text(
              'A personal Gemini key is kept in this device’s secure storage. '
              'The offline Qwen model runs on this device without internet. '
              'Do not send private details to any AI service.',
            ),
            SizedBox(height: 10),
            Text(
              'Signing in is optional. When you are signed in, your profile details, reading settings, notes and study sets are synced to your account (Supabase) so you can use them on other compatible devices. Chat history is synced only if you turn on “Sync chat history”. Guest data stays local and separate.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('About NeuroScript AI'),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Version $kAppVersion',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'An inclusive study chat for students with different learning needs at school, college, university and other learning settings. '
              'It helps students break down their notes for daily learning and exam preparation.',
            ),
            SizedBox(height: 10),
            Text(
              'The profile presets are study preferences, not diagnoses. '
              'The app does not diagnose or treat any condition. Learning benefit '
              'has not been measured yet.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  String _cloudStatusTitle(AppConfig config, CloudAiSettings settings) {
    final hasEdge =
        config.edgeEnabled && ref.read(edgeAccessTokenProvider) != null;
    if (!config.allowCloudAi) return 'Cloud AI is off in this build';
    if (settings.offlineOnly) return 'Offline only — cloud calls are off';
    if (!hasEdge && !settings.hasApiKey) {
      return 'No cloud AI is set up';
    }
    if (!settings.cloudConsent) return 'Cloud AI needs your consent';
    return hasEdge
        ? 'Cloud AI is on through the Supabase Edge Function'
        : 'Cloud AI is on with your personal Gemini key';
  }

  String _cloudStatusDetail(AppConfig config, CloudAiSettings settings) {
    final hasEdge =
        config.edgeEnabled && ref.read(edgeAccessTokenProvider) != null;
    if (!config.allowCloudAi) {
      return 'Gemini API terms allow use only by adults aged 18 or older and not in apps likely used by people under 18. This release uses the on-device model and the rule-based coach. Cloud AI is enabled only in a supervised adult-only evaluation build.';
    }
    if (settings.offlineOnly) {
      return 'Only the on-device model and rule-based coach will answer.';
    }
    if (!hasEdge && !settings.hasApiKey) {
      return 'Sign in to use cloud AI through the Supabase Edge Function, or add a personal Gemini key below. The rule-based coach always works.';
    }
    if (!settings.cloudConsent) {
      return 'Turn on “Allow cloud AI” after reading what is sent. Until then the app stays offline.';
    }
    if (hasEdge) {
      return 'Requests go to the Supabase Edge Function first (signed-in accounts), then the on-device model, then the rule-based coach.';
    }
    return 'Model: ${config.geminiModel}. If Gemini fails or reaches its limit, the on-device model answers, then the rule-based coach.';
  }

  String _circuitLabel(AiDiagnostics d) {
    switch (d.circuitState) {
      case CircuitState.closed:
        return 'Ready';
      case CircuitState.open:
        final until = d.retryAt;
        if (until == null) return 'Cooling down';
        final local = TimeOfDay.fromDateTime(until.toLocal()).format(context);
        return 'Cooling down — next try after $local';
      case CircuitState.halfOpen:
        return 'Testing one request after cooldown';
      case CircuitState.misconfigured:
        return 'Needs a settings fix (no automatic retries)';
    }
  }

  String _sourceLabel(String? source) {
    switch (source) {
      case 'gemini':
        return 'Gemini';
      case 'edge':
        return 'Supabase Edge Function';
      case 'proxy':
        return 'Server (legacy proxy)';
      case 'local':
        return 'On-device model';
      case 'offline':
        return 'Rule-based coach';
      case 'safety':
        return 'Safety notice';
      case null:
        return 'None yet';
      default:
        return source;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile =
        ref.watch(activeProfileProvider).value ?? ProfileType.general;
    final a11y = ref.watch(accessibilityPreferencesProvider);
    final notifier = ref.read(accessibilityPreferencesProvider.notifier);
    final config = ref.watch(appConfigProvider);
    final settingsAsync = ref.watch(aiSettingsProvider);
    final settings = settingsAsync.value ?? const CloudAiSettings();
    final serviceAsync = ref.watch(aiChatServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                const SectionHeader(title: 'Your profile'),
                Card(
                  child: RadioGroup<ProfileType>(
                    groupValue: profile,
                    onChanged: (value) async {
                      if (value == null) return;
                      await ref
                          .read(profileRepositoryProvider)
                          .saveProfile(value);
                      ref.invalidate(activeProfileProvider);
                    },
                    child: Column(
                      children: [
                        for (final p in ProfileType.values)
                          RadioListTile<ProfileType>(
                            value: p,
                            title: Text(
                              p.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(p.description),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Reply language'),
                Card(
                  child: RadioGroup<ReplyLanguage>(
                    groupValue: a11y.replyLanguage,
                    onChanged: (value) async {
                      if (value == null) return;
                      notifier.setReplyLanguage(value);
                      await notifier.persist();
                    },
                    child: Column(
                      children: [
                        for (final language in ReplyLanguage.values)
                          RadioListTile<ReplyLanguage>(
                            value: language,
                            title: Text(
                              language.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(language.description),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Reading comfort'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Text size',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              '${(a11y.textScale * 100).toInt()}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: a11y.textScale,
                          min: 1.0,
                          max: 2.0,
                          divisions: 10,
                          label: '${(a11y.textScale * 100).toInt()}%',
                          onChangeEnd: (_) => notifier.persist(),
                          onChanged: notifier.setTextScale,
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.5,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Sample text at ${(a11y.textScale * 100).toInt()}% size. Change line and letter spacing to match your reading comfort.',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              height: a11y.lineHeight,
                              letterSpacing: a11y.letterSpacing,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Line spacing',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              a11y.lineHeight.toStringAsFixed(2),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: a11y.lineHeight,
                          min: 1.3,
                          max: 2.0,
                          divisions: 14,
                          label: a11y.lineHeight.toStringAsFixed(2),
                          onChangeEnd: (_) => notifier.persist(),
                          onChanged: notifier.setLineHeight,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Letter spacing',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              a11y.letterSpacing.toStringAsFixed(1),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: a11y.letterSpacing,
                          min: 0,
                          max: 2,
                          divisions: 10,
                          label: a11y.letterSpacing.toStringAsFixed(1),
                          onChangeEnd: (_) => notifier.persist(),
                          onChanged: notifier.setLetterSpacing,
                        ),
                        const Divider(height: 22),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reading ruler'),
                          subtitle: const Text(
                            'Show a movable band on chat replies to help keep your place.',
                          ),
                          value: a11y.readingRuler,
                          onChanged: (val) async {
                            notifier.setReadingRuler(val);
                            await notifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Focus mode'),
                          subtitle: const Text(
                            'Hide extra prompt buttons during study.',
                          ),
                          value: a11y.focusMode,
                          onChanged: (val) async {
                            notifier.setFocusMode(val);
                            await notifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reduce motion'),
                          subtitle: const Text('Turn off extra animations.'),
                          value: a11y.reducedMotion,
                          onChanged: (val) async {
                            notifier.setReducedMotion(val);
                            await notifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Stronger outlines'),
                          subtitle: const Text(
                            'Draw darker borders around cards and buttons.',
                          ),
                          value: a11y.highContrast,
                          onChanged: (val) async {
                            notifier.setHighContrast(val);
                            await notifier.persist();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Online AI (Gemini)'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (settingsAsync.isLoading) ...[
                          const LinearProgressIndicator(),
                          const SizedBox(height: 12),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              settings.cloudAllowed
                                  ? Icons.cloud_done_outlined
                                  : settings.offlineOnly
                                  ? Icons.cloud_off_outlined
                                  : Icons.cloud_outlined,
                              color: settings.cloudAllowed
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _cloudStatusTitle(config, settings),
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _cloudStatusDetail(config, settings),
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Allow cloud AI (Gemini)'),
                          subtitle: const Text(
                            'Sends message text, recent chat turns and attached note text to Gemini or your server. Never sends raw photos or PDFs.',
                          ),
                          value:
                              config.allowCloudAi &&
                              settings.cloudConsent &&
                              !settings.offlineOnly,
                          onChanged:
                              settingsAsync.isLoading || !config.allowCloudAi
                              ? null
                              : _toggleConsent,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Offline only'),
                          subtitle: const Text(
                            'Stop all cloud calls. Use the on-device model and rule-based coach.',
                          ),
                          value: settings.offlineOnly,
                          onChanged: settingsAsync.isLoading
                              ? null
                              : _toggleOfflineOnly,
                        ),
                        const Divider(height: 22),
                        Text(
                          'Personal Gemini API key (optional)',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          config.edgeEnabled
                              ? 'Signed-in accounts use the Supabase Edge Function first. A personal key is kept for personal testing only.'
                              : 'For personal testing. Keep the key on this device only and never share it.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (settings.hasApiKey)
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'A key is saved in secure storage on this device.',
                                ),
                              ),
                              TextButton(
                                onPressed: _savingKey ? null : _clearKey,
                                child: const Text('Remove key'),
                              ),
                            ],
                          ),
                        TextField(
                          controller: _keyController,
                          obscureText: _obscureKey,
                          enabled: !_savingKey,
                          autocorrect: false,
                          enableSuggestions: false,
                          maxLines: 1,
                          decoration: InputDecoration(
                            labelText: 'Paste Gemini API key',
                            helperText: 'One line, at least 20 characters. Hidden and never logged.',
                            suffixIcon: IconButton(
                              tooltip: _obscureKey ? 'Show key' : 'Hide key',
                              icon: Icon(
                                _obscureKey
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscureKey = !_obscureKey),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: _savingKey || !config.allowCloudAi
                                  ? null
                                  : _saveKey,
                              icon: const Icon(Icons.save_outlined),
                              label: const Text('Save key'),
                            ),
                            if (_keyMessage != null)
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 360,
                                ),
                                child: Text(
                                  _keyMessage!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: _keyMessageIsError
                                        ? scheme.error
                                        : scheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (config.edgeEnabled) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Supabase Edge Function: ${config.edgeChatUri}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const Divider(height: 24),
                        Text(
                          'AI diagnostics',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        serviceAsync.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (_, _) =>
                              const Text('Could not load AI diagnostics.'),
                          data: (service) => ValueListenableBuilder<AiDiagnostics>(
                            valueListenable: service.diagnostics,
                            builder: (context, d, _) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Provider: ${d.providerLabel}${d.cloudModel != null ? ' · ${d.cloudModel}' : ''}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Circuit: ${_circuitLabel(d)}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Last answer source: ${_sourceLabel(d.lastSource)}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  if (d.lastError != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Last issue: ${d.lastError}',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: scheme.error),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Text(
                                    'These details stay on this device. No keys or chat text are shown.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (d.circuitState != CircuitState.closed)
                                    TextButton.icon(
                                      onPressed: _resetAiStatus,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Reset AI status'),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Offline AI (Qwen3 0.6B)'),
                const OfflineAiCard(),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Account and sync'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.person_outline_rounded,
                          color: scheme.primary,
                        ),
                        title: const Text('Profile and account'),
                        subtitle: const Text(
                          'Sign in, edit your learning profile, sync data or manage your account.',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/profile'),
                      ),
                      const Divider(height: 1),
                      Consumer(
                        builder: (context, ref, _) {
                          final chatSync = ref.watch(chatSyncEnabledProvider);
                          return SwitchListTile(
                            secondary: Icon(
                              Icons.chat_bubble_outline,
                              color: scheme.primary,
                            ),
                            title: const Text('Sync chat history'),
                            subtitle: const Text(
                              'Off by default. When on, your chat messages and attachments text are stored in your account. Notes and study sets sync without this.',
                            ),
                            value: chatSync.value ?? false,
                            onChanged: chatSync.hasValue
                                ? (value) async {
                                    await ref
                                        .read(privacySettingsServiceProvider)
                                        .setChatSyncEnabled(value);
                                    ref.invalidate(chatSyncEnabledProvider);
                                  }
                                : null,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Privacy and about'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.lock_outline,
                          color: scheme.primary,
                        ),
                        title: const Text('How your data is handled'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showPrivacy,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.info_outline,
                          color: scheme.primary,
                        ),
                        title: const Text('About NeuroScript AI'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showAbout,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _confirmDeleteAll,
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Delete all local data'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
