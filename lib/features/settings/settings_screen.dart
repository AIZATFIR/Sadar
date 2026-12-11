// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';

import '../../core/theme.dart';
import '../../models/app_settings.dart';
import '../../models/activity.dart';
import '../../models/habit.dart';
import '../../models/habit_entry.dart';
import '../../domain/sync_operation.dart';
import '../../providers/providers.dart';
import '../../services/secure_storage_service.dart';
import '../../services/firebase_account_service.dart';
import '../../services/activity_sync_service.dart';
import '../../services/habit_sync_service.dart';
import '../../services/reflection_sync_service.dart';
import '../../widgets/google_auth_dialog.dart';
import 'reflection_sync_conflict_review.dart';

// Provider presets
const _providerPresets = [
  ('Google AI', 'https://generativelanguage.googleapis.com/v1beta/openai'),
  ('Groq', 'https://api.groq.com/openai/v1'),
  ('OpenRouter', 'https://openrouter.ai/api/v1'),
  ('OpenAI', 'https://api.openai.com/v1'),
  ('Ollama (local)', 'http://localhost:11434/v1'),
  ('Custom', ''),
];

const _modelSuggestions = [
  // Google AI Studio (free tier, recommended default)
  'gemini-2.5-flash',
  'gemini-2.5-flash-lite',
  'gemini-2.0-flash',
  // Groq (fastest free — sub-second latency)
  'llama-3.3-70b-versatile',
  'llama-3.1-70b-versatile',
  // OpenRouter (free routes)
  'google/gemini-2.0-flash-exp:free',
  'meta-llama/llama-3.3-70b-instruct:free',
  // OpenAI
  'gpt-4o-mini',
  // Local (Ollama)
  'llama3.2:latest',
];

/// Short in-app guide: how to get an API key, per provider.
const _apiKeyGuides = <String, (String url, List<String> steps)>{
  'Google AI': (
    'aistudio.google.com/apikey',
    [
      'Buka aistudio.google.com/apikey, login akun Google',
      'Klik "Create API key" → pilih project (atau buat baru)',
      'Copy key (mulai dengan "AIza...") → paste di bawah',
      'Gratis: model gemini-2.5-flash, kuota harian cukup besar',
    ],
  ),
  'Groq': (
    'console.groq.com/keys',
    [
      'Buka console.groq.com, daftar gratis (email/Google)',
      'Menu "API Keys" → "Create API Key"',
      'Copy key (mulai dengan "gsk_...") → paste di bawah',
      'Paling cepat: respons < 1 detik, free tier 14.400 req/hari',
    ],
  ),
  'OpenRouter': (
    'openrouter.ai/keys',
    [
      'Buka openrouter.ai, login (Google/GitHub)',
      'Menu "Keys" → "Create Key"',
      'Copy key (mulai dengan "sk-or-...") → paste di bawah',
      'Pilih model berakhiran ":free" supaya gratis',
    ],
  ),
  'OpenAI': (
    'platform.openai.com/api-keys',
    [
      'Buka platform.openai.com, login',
      '"API keys" → "Create new secret key"',
      'Copy key (mulai dengan "sk-...") → paste di bawah',
      'Berbayar — perlu isi billing dulu',
    ],
  ),
  'Ollama (local)': (
    'ollama.com/download',
    [
      'Install Ollama dari ollama.com/download',
      'Jalankan: ollama pull llama3.2',
      'API key tidak perlu — kosongkan saja',
      'Gratis & offline, tapi perlu PC yang kuat',
    ],
  ),
};

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.syncOnly = false});

  final bool syncOnly;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool? _is24h;
  int? _clockHandsMode;
  bool? _showMinuteLabels;
  bool? _enableAiAssistant;
  bool? _enableLeftPanel;
  bool? _enableRightPanel;
  String? _themeMode;
  String? _themePalette;
  bool? _trueBlack;
  int? _clockFaceTheme;
  int? _notifLeadMinutes;
  String? _keyLeftPanel;
  String? _keyRightPanel;
  String? _keyAiChat;
  String? _keyPrecisionMode;
  String? _keyPlanningMode;
  bool? _is24hDial;
  bool? _is24hTime;
  bool? _showCurrentTime;
  String? _currentTimeFormat;
  bool? _floatTimeText;
  String? _glowStyle;
  bool? _shareActivities;
  bool _hasRegisteredSyncAccount = false;
  bool _activitySyncBusy = false;
  bool? _shareHabits;
  bool _habitSyncBusy = false;
  bool? _shareReflections;
  bool _reflectionSyncBusy = false;

  void _syncLocal(AppSettings s) {
    _is24h = s.is24h;
    _clockHandsMode = s.clockHandsMode;
    _showMinuteLabels = s.showMinuteLabels;
    _enableAiAssistant = s.enableAiAssistant;
    _enableLeftPanel = s.enableLeftPanel;
    _enableRightPanel = s.enableRightPanel;
    _themeMode = s.themeMode;
    _themePalette = s.themePalette;
    _trueBlack = s.trueBlack;
    _clockFaceTheme = s.clockFaceTheme;
    _notifLeadMinutes = s.notifLeadMinutes;
    _keyLeftPanel = s.keyLeftPanel;
    _keyRightPanel = s.keyRightPanel;
    _keyAiChat = s.keyAiChat;
    _keyPrecisionMode = s.keyPrecisionMode;
    _keyPlanningMode = s.keyPlanningMode;
    _is24hDial = s.is24hDial;
    _is24hTime = s.is24hTime;
    _showCurrentTime = s.showCurrentTime;
    _currentTimeFormat = s.currentTimeFormat;
    _floatTimeText = s.floatTimeText;
    _glowStyle = s.glowStyle;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadActivitySyncConsent());
    unawaited(_loadHabitSyncConsent());
    unawaited(_loadReflectionSyncConsent());
  }

  Future<void> _loadReflectionSyncConsent() async {
    try {
      final service = ref.read(reflectionSyncServiceProvider);
      final enabled = await service.hasCurrentConsent();
      if (!mounted) return;
      setState(() {
        _hasRegisteredSyncAccount = service.hasRegisteredAccount;
        _shareReflections = enabled;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasRegisteredSyncAccount = false;
        _shareReflections = false;
      });
    }
  }

  Future<void> _setReflectionSyncConsent(bool enabled) async {
    final service = ref.read(reflectionSyncServiceProvider);
    if (enabled) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Share daily reflections?'),
          content: Text(ReflectionSyncService.dataScope.join('\n')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Allow sharing'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    } else if (await service.hasPendingOperations()) {
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Stop reflection sharing?'),
          content: const Text(
            'Unsent reflections stay on this device and will not move to another account.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep sharing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Stop sharing'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    setState(() => _reflectionSyncBusy = true);
    try {
      if (enabled) {
        await service.grantConsent();
        if (mounted) setState(() => _shareReflections = true);
        final result = await service.syncReflections();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Reflections: ${result.uploaded} sent, ${result.downloaded} received, ${result.conflicts} need review.',
              ),
            ),
          );
        }
      } else {
        await service.revokeConsent();
        if (mounted) setState(() => _shareReflections = false);
      }
    } catch (error) {
      if (mounted) {
        final consent = await service.hasCurrentConsent();
        if (!mounted) return;
        setState(() => _shareReflections = consent);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Reflection sync: $error')));
      }
    } finally {
      if (mounted) setState(() => _reflectionSyncBusy = false);
    }
  }

  Future<void> _syncReflectionsNow() async {
    final service = ref.read(reflectionSyncServiceProvider);
    setState(() => _reflectionSyncBusy = true);
    try {
      final result = await service.syncReflections();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Reflections: ${result.uploaded} sent, ${result.downloaded} received, ${result.conflicts} need review.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Reflection sync: $error')));
      }
    } finally {
      if (mounted) setState(() => _reflectionSyncBusy = false);
    }
  }

  Future<void> _loadHabitSyncConsent() async {
    try {
      final service = ref.read(habitSyncServiceProvider);
      final enabled = await service.hasCurrentConsent();
      if (!mounted) return;
      setState(() {
        _hasRegisteredSyncAccount = service.hasRegisteredAccount;
        _shareHabits = enabled;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasRegisteredSyncAccount = false;
        _shareHabits = false;
      });
    }
  }

  Future<void> _setHabitSyncConsent(bool enabled) async {
    final service = ref.read(habitSyncServiceProvider);
    setState(() => _habitSyncBusy = true);
    try {
      if (enabled) {
        await service.grantConsent();
        if (mounted) setState(() => _shareHabits = true);
        final result = await service.syncHabits();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Habit sync: ${result.uploaded} sent, ${result.downloaded} received, ${result.conflicts} conflicts.',
              ),
            ),
          );
        }
      } else {
        await service.revokeConsent();
        if (mounted) setState(() => _shareHabits = false);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _shareHabits = null;
          _hasRegisteredSyncAccount = service.hasRegisteredAccount;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Habit sync: $error')));
      }
    } finally {
      if (mounted) setState(() => _habitSyncBusy = false);
    }
  }

  Future<void> _syncHabitsNow() async {
    setState(() => _habitSyncBusy = true);
    try {
      final result = await ref.read(habitSyncServiceProvider).syncHabits();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Habit sync: ${result.uploaded} sent, ${result.downloaded} received, ${result.conflicts} conflicts.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Habit sync: $error')));
      }
    } finally {
      if (mounted) setState(() => _habitSyncBusy = false);
    }
  }

  Future<void> _loadActivitySyncConsent() async {
    try {
      final service = ref.read(activitySyncServiceProvider);
      final enabled = await service.hasCurrentConsent();
      if (!mounted) return;
      setState(() {
        _hasRegisteredSyncAccount = service.hasRegisteredAccount;
        _shareActivities = enabled;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasRegisteredSyncAccount = false;
        _shareActivities = false;
      });
    }
  }

  Future<void> _setActivitySyncConsent(bool enabled) async {
    final service = ref.read(activitySyncServiceProvider);
    setState(() => _activitySyncBusy = true);
    try {
      if (enabled) {
        await service.grantConsent();
        if (mounted) setState(() => _shareActivities = true);
        final result = await service.syncActivities();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Activity sync complete. ${result.conflictedEntities} conflict(s) need review.',
              ),
            ),
          );
        }
      } else {
        final pending = await ref
            .read(activityRepoProvider)
            .pendingSyncOperations(service.currentUid!);
        if (pending.isNotEmpty) {
          if (!mounted) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Stop activity sharing?'),
              content: Text(
                '${pending.length} activity change(s) are waiting to upload. Turning sharing off pauses sync; these changes stay on this device and can upload if you enable sharing again.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Keep sharing'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Stop sharing'),
                ),
              ],
            ),
          );
          if (!mounted) return;
          if (confirmed != true) return;
        }
        await service.revokeConsent();
        if (mounted) setState(() => _shareActivities = false);
      }
    } catch (error) {
      if (mounted) {
        final consent = await service.hasCurrentConsent();
        final hasAccount = service.hasRegisteredAccount;
        if (!mounted) return;
        setState(() {
          _shareActivities = consent;
          _hasRegisteredSyncAccount = hasAccount;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Activity sync: $error')));
      }
    } finally {
      if (mounted) setState(() => _activitySyncBusy = false);
    }
  }

  Future<void> _syncActivitiesNow() async {
    setState(() => _activitySyncBusy = true);
    try {
      final result = await ref
          .read(activitySyncServiceProvider)
          .syncActivities();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Activity sync complete. ${result.conflictedEntities} conflict(s) need review.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Activity sync: $error')));
      }
    } finally {
      if (mounted) setState(() => _activitySyncBusy = false);
    }
  }

  Future<void> _reloadSyncConsents() async {
    await Future.wait([
      _loadActivitySyncConsent(),
      _loadHabitSyncConsent(),
      _loadReflectionSyncConsent(),
    ]);
  }

  Widget _buildSyncOnlySettings(BuildContext context) {
    final account = ref.watch(authStateChangesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Akun & sinkronisasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: account.when(
                loading: () => const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  title: Text('Memeriksa akun'),
                ),
                error: (error, _) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: const Text('Status akun tidak tersedia'),
                  subtitle: const Text(
                    'Data di perangkat ini tetap bisa digunakan.',
                  ),
                ),
                data: (user) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.cloud_sync_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            user?.email ?? 'Data tersimpan di perangkat ini',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      user == null
                          ? 'Masuk untuk menghubungkan perangkat. Setiap jenis data tetap perlu izin sendiri.'
                          : 'Sinkronisasi hanya berjalan untuk jenis data yang kamu izinkan di bawah.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => showGoogleAuthDialog(context, ref),
                        icon: Icon(
                          user == null
                              ? Icons.login_rounded
                              : Icons.manage_accounts_outlined,
                        ),
                        label: Text(
                          user == null ? 'Masuk / buat akun' : 'Kelola akun',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _Section(title: 'Data kegiatan'),
          SwitchListTile(
            title: const Text('Sinkronkan kegiatan'),
            subtitle: const Text(
              'Judul, jadwal, pengulangan, catatan, status selesai, durasi, ikon, dan warna. Izin aplikasi tetap di perangkat.',
            ),
            value: _shareActivities ?? false,
            activeColor: AppPalette.accent,
            onChanged: !_hasRegisteredSyncAccount || _activitySyncBusy
                ? null
                : _setActivitySyncConsent,
          ),
          if (_shareActivities == true)
            ListTile(
              title: const Text('Sinkronkan sekarang'),
              subtitle: const Text(
                'Kirim perubahan dan ambil data yang aman digabung.',
              ),
              trailing: _activitySyncBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              onTap: _activitySyncBusy ? null : _syncActivitiesNow,
            ),
          if (_shareActivities == true &&
              _hasRegisteredSyncAccount &&
              ref.read(activitySyncServiceProvider).currentUid != null)
            _ActivitySyncConflictReview(
              key: ValueKey('activity-$_activitySyncBusy'),
              uid: ref.read(activitySyncServiceProvider).currentUid!,
            ),
          const Divider(),
          const _Section(title: 'Kebiasaan'),
          SwitchListTile(
            title: const Text('Sinkronkan kebiasaan dan progres'),
            subtitle: const Text(
              'Nama, rencana, catatan selesai, catatan harian, dan durasi fokus. Izin aplikasi tetap di perangkat.',
            ),
            value: _shareHabits ?? false,
            activeColor: AppPalette.accent,
            onChanged: !_hasRegisteredSyncAccount || _habitSyncBusy
                ? null
                : _setHabitSyncConsent,
          ),
          if (_shareHabits == true)
            ListTile(
              title: const Text('Sinkronkan sekarang'),
              subtitle: const Text('Perbarui kebiasaan dan progres.'),
              trailing: _habitSyncBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              onTap: _habitSyncBusy ? null : _syncHabitsNow,
            ),
          if (_shareHabits == true &&
              _hasRegisteredSyncAccount &&
              ref.read(habitSyncServiceProvider).currentUid != null)
            _HabitSyncConflictReview(
              key: ValueKey('habit-$_habitSyncBusy'),
              uid: ref.read(habitSyncServiceProvider).currentUid!,
            ),
          const Divider(),
          const _Section(title: 'Refleksi harian'),
          SwitchListTile(
            title: const Text('Sinkronkan refleksi'),
            subtitle: Text(ReflectionSyncService.dataScope.join(' ')),
            value: _shareReflections ?? false,
            activeColor: AppPalette.accent,
            onChanged: !_hasRegisteredSyncAccount || _reflectionSyncBusy
                ? null
                : _setReflectionSyncConsent,
          ),
          if (_shareReflections == true)
            ListTile(
              title: const Text('Sinkronkan sekarang'),
              subtitle: const Text('Perbarui refleksi yang tersimpan.'),
              trailing: _reflectionSyncBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              onTap: _reflectionSyncBusy ? null : _syncReflectionsNow,
            ),
          if (_shareReflections == true && _hasRegisteredSyncAccount)
            ReflectionSyncConflictReview(
              key: ValueKey('reflection-$_reflectionSyncBusy'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.syncOnly) {
      ref.listen(authStateChangesProvider, (previous, next) {
        if (previous?.valueOrNull?.uid != next.valueOrNull?.uid) {
          unawaited(_reloadSyncConsents());
        }
      });
      return _buildSyncOnlySettings(context);
    }

    final settingsAsync = ref.watch(settingsProvider);

    // Listen to changes in settings provider to sync local state
    ref.listen<AsyncValue<AppSettings>>(settingsProvider, (prev, next) {
      if (next is AsyncData<AppSettings>) {
        setState(() {
          _syncLocal(next.value);
        });
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (s) {
          // Initialize if null
          if (_is24h == null) {
            _syncLocal(s);
          }

          final curClockHandsMode = _clockHandsMode!;
          final curShowMinuteLabels = _showMinuteLabels!;
          final curEnableAiAssistant = _enableAiAssistant!;
          final curEnableLeftPanel = _enableLeftPanel!;
          final curEnableRightPanel = _enableRightPanel!;
          final curThemeMode = _themeMode!;
          final curTrueBlack = _trueBlack!;
          final curClockFaceTheme = _clockFaceTheme!;
          final curNotifLeadMinutes = _notifLeadMinutes!;
          final curKeyLeftPanel = _keyLeftPanel ?? s.keyLeftPanel;
          final curKeyRightPanel = _keyRightPanel ?? s.keyRightPanel;
          final curKeyAiChat = _keyAiChat ?? s.keyAiChat;
          final curKeyPrecisionMode = _keyPrecisionMode ?? s.keyPrecisionMode;
          final curKeyPlanningMode = _keyPlanningMode ?? s.keyPlanningMode;

          return ListView(
            children: [
              // ── Simple Mode ──────────────────────────────────────────────────
              const _Section(title: 'Mode'),
              SwitchListTile(
                title: const Text('Simple Mode'),
                subtitle: const Text(
                  'Flat, lightweight UI without glowing effects',
                ),
                value: curClockFaceTheme >= 5,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _clockFaceTheme = v ? 5 : 1;
                    if (v) {
                      // Automatically force 12h in simple mode to match old Linux app layout
                      _is24h = false;
                      _is24hDial = false;
                      _is24hTime = false;
                    }
                  });
                  _save(
                    s,
                    clockFaceTheme: v ? 5 : 1,
                    is24h: v ? false : null,
                    is24hDial: v ? false : null,
                    is24hTime: v ? false : null,
                  );
                },
              ),

              const Divider(),
              // ── Time & Display ──────────────────────────────────────────────
              const _Section(title: 'Time & Display'),
              SwitchListTile(
                title: const Text('24-hour Time Format'),
                subtitle: Text(
                  (_is24hTime ?? false)
                      ? 'Digital displays show 13:45'
                      : 'Digital displays show 1:45 PM',
                ),
                value: _is24hTime ?? false,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _is24hTime = v;
                  });
                  _save(s, is24hTime: v);
                },
              ),
              SwitchListTile(
                title: const Text('24-hour Clock Dial'),
                subtitle: Text(
                  (_is24hDial ?? false)
                      ? 'Dial shows 0-23 (24h sweep)'
                      : 'Dial shows 1-12 (12h sweep)',
                ),
                value: _is24hDial ?? false,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _is24hDial = v;
                    _is24h = v;
                  });
                  _save(s, is24hDial: v, is24h: v);
                },
              ),
              SwitchListTile(
                title: const Text('Show Current Time Tip'),
                subtitle: const Text(
                  'Display time bubble at the tip of the hand',
                ),
                value: _showCurrentTime ?? true,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _showCurrentTime = v;
                  });
                  _save(s, showCurrentTime: v);
                },
              ),
              if (_showCurrentTime ?? true) ...[
                ListTile(
                  title: const Text('Current Time Format'),
                  subtitle: const Text(
                    'Choose how detailed the time bubble is',
                  ),
                  trailing: DropdownButton<String>(
                    value: _currentTimeFormat ?? 'short',
                    dropdownColor: const Color(0xFF1E1F24),
                    items: const [
                      DropdownMenuItem(
                        value: 'short',
                        child: Text('Hours & Minutes'),
                      ),
                      DropdownMenuItem(
                        value: 'seconds',
                        child: Text('Hours, Minutes, Seconds'),
                      ),
                      DropdownMenuItem(
                        value: 'detailed',
                        child: Text('Detailed (Date + Time)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _currentTimeFormat = v;
                        });
                        _save(s, currentTimeFormat: v);
                      }
                    },
                  ),
                ),
                SwitchListTile(
                  title: const Text('Floating Time Text'),
                  subtitle: const Text(
                    'Remove background capsule to let the text float',
                  ),
                  value: _floatTimeText ?? false,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    setState(() {
                      _floatTimeText = v;
                    });
                    _save(s, floatTimeText: v);
                  },
                ),
              ],

              // ── Clock Hands ─────────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'Clock Hands'),
              RadioListTile(
                title: const Text('1 hand — precision'),
                subtitle: const Text('Single hand, 1 revolution per 12h'),
                value: 1,
                groupValue: curClockHandsMode,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _clockHandsMode = v;
                    });
                    _save(s, clockHandsMode: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('2 hands — hour + minute'),
                value: 2,
                groupValue: curClockHandsMode,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _clockHandsMode = v;
                    });
                    _save(s, clockHandsMode: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('3 hands — hour + minute + second'),
                value: 3,
                groupValue: curClockHandsMode,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _clockHandsMode = v;
                    });
                    _save(s, clockHandsMode: v);
                  }
                },
              ),

              // ── Clock Display ───────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'Clock Display'),
              SwitchListTile(
                title: const Text('Minute labels'),
                subtitle: const Text('Show 5, 10, 15… on clock ring'),
                value: curShowMinuteLabels,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _showMinuteLabels = v;
                  });
                  _save(s, showMinuteLabels: v);
                },
              ),

              // ── UI Panels ───────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'UI Layout'),
              SwitchListTile(
                title: const Text('AI Assistant'),
                subtitle: const Text('Show bottom AI trigger button'),
                value: curEnableAiAssistant,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _enableAiAssistant = v;
                  });
                  _save(s, enableAiAssistant: v);
                },
              ),
              SwitchListTile(
                title: const Text('Left Panel (Current Focus)'),
                subtitle: const Text('Show left sidebar on wide screens'),
                value: curEnableLeftPanel,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _enableLeftPanel = v;
                  });
                  _save(s, enableLeftPanel: v);
                },
              ),
              SwitchListTile(
                title: const Text('Right Panel (Timeline)'),
                subtitle: const Text('Show right sidebar on wide screens'),
                value: curEnableRightPanel,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _enableRightPanel = v;
                  });
                  _save(s, enableRightPanel: v);
                },
              ),

              // ── Theme ───────────────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'Theme'),
              RadioListTile(
                title: const Text('Dark'),
                value: 'dark',
                groupValue: curThemeMode,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _themeMode = v;
                    });
                    _save(s, themeMode: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('Light'),
                value: 'light',
                groupValue: curThemeMode,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _themeMode = v;
                    });
                    _save(s, themeMode: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('System'),
                value: 'system',
                groupValue: curThemeMode,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _themeMode = v;
                    });
                    _save(s, themeMode: v);
                  }
                },
              ),
              SwitchListTile(
                title: const Text('True black (AMOLED)'),
                subtitle: const Text('Pure black background in dark theme'),
                value: curTrueBlack,
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  setState(() {
                    _trueBlack = v;
                  });
                  _save(s, trueBlack: v);
                },
              ),

              const Divider(),
              const _Section(title: 'Eye-Friendly Palette'),
              RadioListTile(
                title: const Text('📖 Full Book / Journal Paper'),
                subtitle: const Text(
                  'Vintage warm paper & ink aesthetic (Anti-Glare & Ultra Eye-Friendly)',
                ),
                value: 'full_book',
                groupValue: _themePalette ?? 'executive',
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _themePalette = v);
                    _save(s, themePalette: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('Warm Sunset Sepia'),
                subtitle: const Text(
                  'Warm amber tones with blue-light reduction',
                ),
                value: 'sepia',
                groupValue: _themePalette ?? 'executive',
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _themePalette = v);
                    _save(s, themePalette: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('Soft Sage & Emerald'),
                subtitle: const Text(
                  'Eye-soothing green tones for long work sessions',
                ),
                value: 'sage',
                groupValue: _themePalette ?? 'executive',
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _themePalette = v);
                    _save(s, themePalette: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('OLED Executive Gold'),
                subtitle: const Text('Muted gold & obsidian midnight'),
                value: 'executive',
                groupValue: _themePalette ?? 'executive',
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _themePalette = v);
                    _save(s, themePalette: v);
                  }
                },
              ),
              RadioListTile(
                title: const Text('Soft Cream Dark'),
                subtitle: const Text('Gentle indigo & soft slate contrast'),
                value: 'cream',
                groupValue: _themePalette ?? 'executive',
                activeColor: AppPalette.accent,
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _themePalette = v);
                    _save(s, themePalette: v);
                  }
                },
              ),

              // ── Clock Face Theme ─────────────────────────────────────────────
              if (curClockFaceTheme < 5 || curClockFaceTheme == 7) ...[
                const Divider(),
                const _Section(title: 'Clock Face Theme'),
                RadioListTile<int>(
                  title: const Text('📖 Pastel Book (Parchment & Inked Serif)'),
                  subtitle: const Text(
                    'Calming muted pastel tones, zero glare, ultra lightweight',
                  ),
                  value: 7,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
                RadioListTile<int>(
                  title: const Text('Default (Warm Amber)'),
                  value: 1,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
                RadioListTile<int>(
                  title: const Text('Elegance (White-Glow)'),
                  value: 2,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
                RadioListTile<int>(
                  title: const Text('Blue-Glow'),
                  value: 3,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
                RadioListTile<int>(
                  title: const Text('Purple-Glow'),
                  value: 4,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
                const Divider(),
                const _Section(title: 'Glow Style'),
                RadioListTile<String>(
                  title: const Text('Default Glow'),
                  subtitle: const Text(
                    'Full glowing aura with background capsule',
                  ),
                  value: 'default',
                  groupValue: _glowStyle ?? 'default',
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _glowStyle = v;
                      });
                      _save(s, glowStyle: v);
                    }
                  },
                ),
                RadioListTile<String>(
                  title: const Text('Floating Text (No Background)'),
                  subtitle: const Text(
                    'Vibrant floating text with no capsule background',
                  ),
                  value: 'floating',
                  groupValue: _glowStyle ?? 'default',
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _glowStyle = v;
                      });
                      _save(s, glowStyle: v);
                    }
                  },
                ),
                RadioListTile<String>(
                  title: const Text('Subtle Glow'),
                  subtitle: const Text(
                    'Minimal accent glow with background capsule',
                  ),
                  value: 'subtle',
                  groupValue: _glowStyle ?? 'default',
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _glowStyle = v;
                      });
                      _save(s, glowStyle: v);
                    }
                  },
                ),
                RadioListTile<String>(
                  title: const Text('Disable Glow'),
                  subtitle: const Text(
                    'Flat hands and markings with no glowing effects',
                  ),
                  value: 'off',
                  groupValue: _glowStyle ?? 'default',
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _glowStyle = v;
                      });
                      _save(s, glowStyle: v);
                    }
                  },
                ),
              ] else ...[
                const Divider(),
                const _Section(title: 'Simple Clock Style'),
                RadioListTile<int>(
                  title: const Text('Simple Flat'),
                  value: 5,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
                RadioListTile<int>(
                  title: const Text('Simple Mode Classic'),
                  value: 6,
                  groupValue: curClockFaceTheme,
                  activeColor: AppPalette.accent,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _clockFaceTheme = v;
                      });
                      _save(s, clockFaceTheme: v);
                    }
                  },
                ),
              ],

              // ── Notifications ───────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'Notifications'),
              ListTile(
                title: const Text('Lead time'),
                subtitle: Text('$curNotifLeadMinutes minute(s) before'),
                trailing: DropdownButton<int>(
                  value: curNotifLeadMinutes,
                  items: const [1, 5, 10, 15]
                      .map(
                        (v) =>
                            DropdownMenuItem(value: v, child: Text('$v min')),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _notifLeadMinutes = v;
                      });
                      _save(s, notifLeadMinutes: v);
                    }
                  },
                ),
              ),

              // ── AI Assistant ─────────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'AI Assistant'),
              _AiConfigTile(
                s: s,
                onSave: (baseUrl, apiKey, model) {
                  _save(
                    s,
                    aiBaseUrl: baseUrl,
                    aiApiKey: apiKey,
                    aiModel: model,
                  );
                },
              ),

              // ── Keyboard Shortcuts ──────────────────────────────────────────
              const Divider(),
              const _Section(title: 'Keyboard Shortcuts'),
              ListTile(
                title: const Text('Toggle Left Panel'),
                subtitle: Text('Current shortcut: Ctrl + $curKeyLeftPanel'),
                trailing: TextButton(
                  onPressed: () {
                    _recordKeybind('Toggle Left Panel', curKeyLeftPanel, (
                      newKey,
                    ) {
                      setState(() {
                        _keyLeftPanel = newKey;
                      });
                      _save(s, keyLeftPanel: newKey);
                    });
                  },
                  child: const Text('Change'),
                ),
              ),
              ListTile(
                title: const Text('Toggle Right Panel'),
                subtitle: Text('Current shortcut: Ctrl + $curKeyRightPanel'),
                trailing: TextButton(
                  onPressed: () {
                    _recordKeybind('Toggle Right Panel', curKeyRightPanel, (
                      newKey,
                    ) {
                      setState(() {
                        _keyRightPanel = newKey;
                      });
                      _save(s, keyRightPanel: newKey);
                    });
                  },
                  child: const Text('Change'),
                ),
              ),
              ListTile(
                title: const Text('Toggle AI Chat'),
                subtitle: Text('Current shortcut: Ctrl + $curKeyAiChat'),
                trailing: TextButton(
                  onPressed: () {
                    _recordKeybind('Toggle AI Chat', curKeyAiChat, (newKey) {
                      setState(() {
                        _keyAiChat = newKey;
                      });
                      _save(s, keyAiChat: newKey);
                    });
                  },
                  child: const Text('Change'),
                ),
              ),
              ListTile(
                title: const Text('Toggle Precision Mode'),
                subtitle: Text('Current shortcut: Ctrl + $curKeyPrecisionMode'),
                trailing: TextButton(
                  onPressed: () {
                    _recordKeybind(
                      'Toggle Precision Mode',
                      curKeyPrecisionMode,
                      (newKey) {
                        setState(() {
                          _keyPrecisionMode = newKey;
                        });
                        _save(s, keyPrecisionMode: newKey);
                      },
                    );
                  },
                  child: const Text('Change'),
                ),
              ),
              ListTile(
                title: const Text('Toggle Planning Mode'),
                subtitle: Text('Current shortcut: Ctrl + $curKeyPlanningMode'),
                trailing: TextButton(
                  onPressed: () {
                    _recordKeybind('Toggle Planning Mode', curKeyPlanningMode, (
                      newKey,
                    ) {
                      setState(() {
                        _keyPlanningMode = newKey;
                      });
                      _save(s, keyPlanningMode: newKey);
                    });
                  },
                  child: const Text('Change'),
                ),
              ),

              // ── About ───────────────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'Activity Sync'),
              SwitchListTile(
                title: const Text('Share activities across devices'),
                subtitle: Text(
                  _hasRegisteredSyncAccount
                      ? 'Shares title, date/time, recurrence, description, completion and duration, plus icon/color, group, importance, deadline, lock, exclusions and timestamps. Active timer state and app-local preset/habit links stay on this device. Separate from goal sharing.'
                      : 'Sign in with a registered account to enable activity sharing.',
                ),
                value: _shareActivities ?? false,
                activeColor: AppPalette.accent,
                onChanged: !_hasRegisteredSyncAccount || _activitySyncBusy
                    ? null
                    : _setActivitySyncConsent,
              ),
              if (_shareActivities == true)
                ListTile(
                  title: const Text('Sync activities now'),
                  subtitle: const Text(
                    'Upload saved changes and import non-conflicting activity updates.',
                  ),
                  trailing: _activitySyncBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  onTap: _activitySyncBusy ? null : _syncActivitiesNow,
                ),
              if (_shareActivities == true &&
                  _hasRegisteredSyncAccount &&
                  ref.read(activitySyncServiceProvider).currentUid != null)
                _ActivitySyncConflictReview(
                  key: ValueKey(_activitySyncBusy),
                  uid: ref.read(activitySyncServiceProvider).currentUid!,
                ),

              const Divider(),
              const _Section(title: 'Habit Sync'),
              SwitchListTile(
                title: const Text('Share habits and progress'),
                subtitle: const Text(
                  'Separate permission from activity sharing. Shares habit names, plans, completion history, notes and focus duration. Allowed apps stay on this device.',
                ),
                value: _shareHabits ?? false,
                activeColor: AppPalette.accent,
                onChanged: !_hasRegisteredSyncAccount || _habitSyncBusy
                    ? null
                    : _setHabitSyncConsent,
              ),
              if (_shareHabits == true)
                ListTile(
                  title: const Text('Sync habits now'),
                  subtitle: const Text(
                    'Bring saved habits and progress up to date on this device.',
                  ),
                  trailing: _habitSyncBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  onTap: _habitSyncBusy ? null : _syncHabitsNow,
                ),
              if (_shareHabits == true &&
                  _hasRegisteredSyncAccount &&
                  ref.read(habitSyncServiceProvider).currentUid != null)
                _HabitSyncConflictReview(
                  key: ValueKey(_habitSyncBusy),
                  uid: ref.read(habitSyncServiceProvider).currentUid!,
                ),

              const Divider(),
              const _Section(title: 'Reflection Sync'),
              SwitchListTile(
                title: const Text('Share daily reflections'),
                subtitle: Text(
                  _hasRegisteredSyncAccount
                      ? ReflectionSyncService.dataScope.join(' ')
                      : 'Sign in with a registered account to enable reflection sharing.',
                ),
                value: _shareReflections ?? false,
                activeColor: AppPalette.accent,
                onChanged: !_hasRegisteredSyncAccount || _reflectionSyncBusy
                    ? null
                    : _setReflectionSyncConsent,
              ),
              if (_shareReflections == true)
                ListTile(
                  title: const Text('Sync reflections now'),
                  subtitle: const Text(
                    'Upload saved reflections and bring non-conflicting versions here.',
                  ),
                  trailing: _reflectionSyncBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  onTap: _reflectionSyncBusy ? null : _syncReflectionsNow,
                ),
              if (_shareReflections == true && _hasRegisteredSyncAccount)
                ReflectionSyncConflictReview(
                  key: ValueKey(_reflectionSyncBusy),
                ),

              // ── About ───────────────────────────────────────────────────────
              const Divider(),
              const _Section(title: 'About'),
              const ListTile(
                title: Text('Focus Clock'),
                subtitle: Text('v0.3.0'),
              ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  void _recordKeybind(
    String label,
    String currentKey,
    Function(String newKey) onSaved,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Focus(
          autofocus: true,
          onKeyEvent: (node, event) {
            if (event is KeyDownEvent) {
              final keyLabel = event.logicalKey.keyLabel;
              if (event.logicalKey == LogicalKeyboardKey.escape) {
                Navigator.of(context).pop();
                return KeyEventResult.handled;
              }
              if (keyLabel.isNotEmpty) {
                onSaved(keyLabel);
                Navigator.of(context).pop();
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
          child: AlertDialog(
            backgroundColor: const Color(0xFF1E1F24),
            title: Text(
              'Assign Key for $label',
              style: const TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Press any key to assign it as the new shortcut.\nKey combinations will use Ctrl + [Key].',
                  style: TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppPalette.accent.withOpacity(0.3),
                    ),
                  ),
                  child: Text(
                    'Current: Ctrl + $currentKey',
                    style: TextStyle(
                      color: AppPalette.accent,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Press Esc to cancel',
                  style: TextStyle(color: Colors.white30, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _save(
    AppSettings s, {
    bool? is24h,
    int? clockHandsMode,
    String? themeMode,
    String? themePalette,
    bool? trueBlack,
    int? notifLeadMinutes,
    bool? showMinuteLabels,
    int? clockFaceTheme,
    String? aiBaseUrl,
    String? aiApiKey,
    String? aiModel,
    bool? enableAiAssistant,
    bool? enableLeftPanel,
    bool? enableRightPanel,
    String? keyLeftPanel,
    String? keyRightPanel,
    String? keyAiChat,
    String? keyPrecisionMode,
    String? keyPlanningMode,
    bool? is24hDial,
    bool? is24hTime,
    bool? showCurrentTime,
    String? currentTimeFormat,
    bool? floatTimeText,
    String? glowStyle,
  }) {
    final next = AppSettings()
      ..id = s.id
      ..is24h = is24h ?? s.is24h
      ..clockHandsMode = clockHandsMode ?? s.clockHandsMode
      ..themeMode = themeMode ?? s.themeMode
      ..themePalette = themePalette ?? s.themePalette
      ..trueBlack = trueBlack ?? s.trueBlack
      ..notifLeadMinutes = notifLeadMinutes ?? s.notifLeadMinutes
      ..showMinuteLabels = showMinuteLabels ?? s.showMinuteLabels
      ..clockFaceTheme = clockFaceTheme ?? s.clockFaceTheme
      ..aiBaseUrl = aiBaseUrl ?? s.aiBaseUrl
      ..aiApiKey = aiApiKey ?? s.aiApiKey
      ..aiModel = aiModel ?? s.aiModel
      ..enableAiAssistant = enableAiAssistant ?? s.enableAiAssistant
      ..enableLeftPanel = enableLeftPanel ?? s.enableLeftPanel
      ..enableRightPanel = enableRightPanel ?? s.enableRightPanel
      ..keyLeftPanel = keyLeftPanel ?? s.keyLeftPanel
      ..keyRightPanel = keyRightPanel ?? s.keyRightPanel
      ..keyAiChat = keyAiChat ?? s.keyAiChat
      ..keyPrecisionMode = keyPrecisionMode ?? s.keyPrecisionMode
      ..keyPlanningMode = keyPlanningMode ?? s.keyPlanningMode
      ..is24hDial = is24hDial ?? s.is24hDial
      ..is24hTime = is24hTime ?? s.is24hTime
      ..showCurrentTime = showCurrentTime ?? s.showCurrentTime
      ..currentTimeFormat = currentTimeFormat ?? s.currentTimeFormat
      ..floatTimeText = floatTimeText ?? s.floatTimeText
      ..glowStyle = glowStyle ?? s.glowStyle
      ..activitySyncSourceStoreId = s.activitySyncSourceStoreId;
    ref.read(settingsRepoProvider).update(next);
  }
}

// ── AI Config tile ────────────────────────────────────────────────────────────

class _AiConfigTile extends StatefulWidget {
  const _AiConfigTile({required this.s, required this.onSave});
  final AppSettings s;
  final void Function(String baseUrl, String apiKey, String model) onSave;

  @override
  State<_AiConfigTile> createState() => _AiConfigTileState();
}

class _AiConfigTileState extends State<_AiConfigTile> {
  late TextEditingController _urlCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _modelCtrl;
  bool _obscureKey = true;
  bool _showGuide = false;
  String _selectedPreset = 'Google AI';

  bool _voiceEnabled = true;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.s.aiBaseUrl);
    _keyCtrl = TextEditingController(text: widget.s.aiApiKey);
    _modelCtrl = TextEditingController(text: widget.s.aiModel);

    final match = _providerPresets
        .where((p) => p.$2 == widget.s.aiBaseUrl)
        .firstOrNull;
    _selectedPreset = match?.$1 ?? 'Custom';
    _loadSecureStorage();
  }

  Future<void> _loadSecureStorage() async {
    final storage = SecureStorageService();
    final geminiKey = await storage.getGeminiApiKey();
    final serverUrl = await storage.getBackendServerUrl();
    final vEnabled = await storage.isVoiceEnabled();

    if (mounted) {
      setState(() {
        if (geminiKey != null && geminiKey.isNotEmpty) {
          _keyCtrl.text = geminiKey;
        }
        if (serverUrl.isNotEmpty) {
          _urlCtrl.text = serverUrl;
        }
        _voiceEnabled = vEnabled;
      });
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  static const _defaultModelFor = {
    'Google AI': 'gemini-2.5-flash',
    'Groq': 'llama-3.3-70b-versatile',
    'OpenRouter': 'google/gemini-2.0-flash-exp:free',
    'OpenAI': 'gpt-4o-mini',
    'Ollama (local)': 'llama3.2:latest',
  };

  void _pickPreset(String name) {
    final preset = _providerPresets.firstWhere((p) => p.$1 == name);
    setState(() {
      _selectedPreset = name;
      if (preset.$2.isNotEmpty) _urlCtrl.text = preset.$2;
      final m = _defaultModelFor[name];
      if (m != null) {
        _modelCtrl.text = m;
        _acFieldCtrl?.text = m;
      }
    });
  }

  TextEditingController? _acFieldCtrl;

  @override
  Widget build(BuildContext context) {
    final saved = widget.s.aiApiKey.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Provider selector
          const Text(
            'Provider',
            style: TextStyle(fontSize: 13, color: AppPalette.textDim),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _providerPresets.map((p) {
                final selected = _selectedPreset == p.$1;
                return GestureDetector(
                  onTap: () => _pickPreset(p.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppPalette.accent.withValues(alpha: 0.2)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? AppPalette.accent : AppPalette.stroke,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Text(
                      p.$1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: selected ? AppPalette.accent : AppPalette.text,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // How-to-get-API-key guide (per provider)
          if (_apiKeyGuides.containsKey(_selectedPreset)) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => setState(() => _showGuide = !_showGuide),
              child: Row(
                children: [
                  Icon(
                    _showGuide
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size: 16,
                    color: AppPalette.accent,
                  ),
                  const Text(
                    'Cara dapat API key (gratis)',
                    style: TextStyle(fontSize: 12, color: AppPalette.accent),
                  ),
                ],
              ),
            ),
            if (_showGuide)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppPalette.accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppPalette.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🔗 ${_apiKeyGuides[_selectedPreset]!.$1}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ..._apiKeyGuides[_selectedPreset]!.$2.asMap().entries.map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '${e.key + 1}. ${e.value}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            color: AppPalette.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],

          const SizedBox(height: 14),

          // Base URL
          const Text(
            'Base URL',
            style: TextStyle(fontSize: 13, color: AppPalette.textDim),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _urlCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              hintText: 'https://openrouter.ai/api/v1',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // API Key
          const Text(
            'API Key',
            style: TextStyle(fontSize: 13, color: AppPalette.textDim),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _keyCtrl,
            obscureText: _obscureKey,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'sk-or-...',
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureKey
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Model
          Row(
            children: [
              const Text(
                'Model',
                style: TextStyle(fontSize: 13, color: AppPalette.textDim),
              ),
              const Spacer(),
              const Text(
                '💡 Google AI = gratis · Groq = tercepat',
                style: TextStyle(fontSize: 11, color: AppPalette.textDim),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Autocomplete<String>(
            initialValue: TextEditingValue(text: _modelCtrl.text),
            optionsBuilder: (v) => _modelSuggestions
                .where((m) => m.toLowerCase().contains(v.text.toLowerCase()))
                .toList(),
            onSelected: (v) => _modelCtrl.text = v,
            fieldViewBuilder: (ctx, ctrl, focusNode, onSubmit) {
              _acFieldCtrl = ctrl;
              return TextField(
                controller: ctrl,
                focusNode: focusNode,
                onChanged: (v) => _modelCtrl.text = v,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'gemini-2.5-flash',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 10),
          SwitchListTile(
            title: const Text('Aura Voice Output (TTS)'),
            subtitle: const Text('Suara respons AI Aura via Text-to-Speech'),
            value: _voiceEnabled,
            activeColor: AppPalette.accent,
            contentPadding: EdgeInsets.zero,
            onChanged: (v) {
              setState(() => _voiceEnabled = v);
              SecureStorageService().setVoiceEnabled(v);
            },
          ),
          const SizedBox(height: 14),

          // Save button + status
          Row(
            children: [
              if (saved) ...[
                const Icon(Icons.check_circle, size: 14, color: Colors.green),
                const SizedBox(width: 4),
                const Text(
                  'Connected',
                  style: TextStyle(fontSize: 12, color: Colors.green),
                ),
                const Spacer(),
              ] else if (const String.fromEnvironment(
                'DEMO_AI_KEY',
              ).isNotEmpty) ...[
                const Icon(Icons.stars, size: 14, color: AppPalette.accent),
                const SizedBox(width: 4),
                const Text(
                  'Demo Mode Active',
                  style: TextStyle(fontSize: 12, color: AppPalette.accent),
                ),
                const Spacer(),
              ] else
                const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.accent,
                  foregroundColor: Colors.black,
                ),
                onPressed: () async {
                  final key = _keyCtrl.text.trim();
                  final url = _urlCtrl.text.trim();
                  final model = _modelCtrl.text.trim();

                  final storage = SecureStorageService();
                  await storage.setGeminiApiKey(key);
                  await storage.setBackendServerUrl(url);
                  await storage.setVoiceEnabled(_voiceEnabled);

                  widget.onSave(url, key, model);

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Pengaturan Aura AI & Voice Berhasil Disimpan!',
                        ),
                      ),
                    );
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivitySyncConflictReview extends ConsumerStatefulWidget {
  const _ActivitySyncConflictReview({super.key, required this.uid});
  final String uid;

  @override
  ConsumerState<_ActivitySyncConflictReview> createState() =>
      _ActivitySyncConflictReviewState();
}

class _ActivitySyncConflictReviewState
    extends ConsumerState<_ActivitySyncConflictReview> {
  late Future<({List<SyncOperation> conflicts, List<Activity> activities})>
  _snapshot;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _snapshot = _load();
  }

  Future<({List<SyncOperation> conflicts, List<Activity> activities})>
  _load() async {
    final service = ref.read(activitySyncServiceProvider);
    if (service.currentUid != widget.uid ||
        !await service.hasConsent(widget.uid)) {
      return (
        conflicts: const <SyncOperation>[],
        activities: const <Activity>[],
      );
    }
    final repo = ref.read(activityRepoProvider);
    return (
      conflicts: await repo.activityConflictOperations(widget.uid),
      activities: await repo.getSyncableActivities(),
    );
  }

  Future<void> _resolve(
    SyncOperation operation, {
    required bool keepLocal,
  }) async {
    setState(() => _busy = '${operation.entityKey}:${operation.operationId}');
    try {
      final service = ref.read(activitySyncServiceProvider);
      await ref
          .read(activityRepoProvider)
          .resolveActivityConflict(
            operation,
            ownerUid: widget.uid,
            keepLocal: keepLocal,
            isStillAuthorized: () async =>
                service.hasRegisteredAccount &&
                service.currentUid == widget.uid &&
                await service.hasConsent(widget.uid) &&
                service.currentUid == widget.uid,
          );
      if (mounted) setState(() => _snapshot = _load());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Activity conflict could not be resolved: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  String _localSummary(Activity? activity) => activity == null
      ? 'Deleted on this device'
      : '${activity.title} · ${activity.date.year}-${activity.date.month.toString().padLeft(2, '0')}-${activity.date.day.toString().padLeft(2, '0')} · ${activity.startMinute}-${activity.endMinute}';

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _snapshot,
    builder: (context, snapshot) {
      final data = snapshot.data;
      if (data == null || data.conflicts.isEmpty) {
        return const SizedBox.shrink();
      }
      final grouped = <String, List<SyncOperation>>{};
      for (final operation in data.conflicts) {
        grouped.putIfAbsent(operation.entityKey, () => []).add(operation);
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Activity changes need your choice',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const Text(
              'Both versions are saved on this device. Choose which version to keep.',
            ),
            for (final entry in grouped.entries)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'On this device: ${_localSummary(data.activities.where((a) => a.syncId == entry.key).firstOrNull)}',
                      ),
                      for (final operation in entry.value)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              operation.tombstone
                                  ? 'Remote version: deleted'
                                  : 'Remote version: ${operation.payload['title']} · ${operation.payload['date']} · ${operation.payload['startMinute']}-${operation.payload['endMinute']}',
                            ),
                            TextButton(
                              onPressed: _busy == null
                                  ? () => _resolve(operation, keepLocal: false)
                                  : null,
                              child: const Text('Apply this remote version'),
                            ),
                          ],
                        ),
                      TextButton(
                        onPressed: _busy == null
                            ? () => _resolve(entry.value.last, keepLocal: true)
                            : null,
                        child: const Text('Keep this device’s version'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _HabitSyncConflictReview extends ConsumerStatefulWidget {
  const _HabitSyncConflictReview({super.key, required this.uid});
  final String uid;

  @override
  ConsumerState<_HabitSyncConflictReview> createState() =>
      _HabitSyncConflictReviewState();
}

class _HabitSyncConflictReviewState
    extends ConsumerState<_HabitSyncConflictReview> {
  late Future<
    ({
      List<SyncOperation> operations,
      List<Habit> habits,
      List<HabitEntry> entries,
    })
  >
  _snapshot;
  String? _busyOperation;

  @override
  void initState() {
    super.initState();
    _snapshot = _load();
  }

  Future<
    ({
      List<SyncOperation> operations,
      List<Habit> habits,
      List<HabitEntry> entries,
    })
  >
  _load() async {
    final service = ref.read(habitSyncServiceProvider);
    if (service.currentUid != widget.uid ||
        !await service.hasCurrentConsent()) {
      return (
        operations: const <SyncOperation>[],
        habits: const <Habit>[],
        entries: const <HabitEntry>[],
      );
    }
    final isar = ref.read(isarProvider);
    if (isar == null) {
      return (
        operations: const <SyncOperation>[],
        habits: const <Habit>[],
        entries: const <HabitEntry>[],
      );
    }
    return (
      operations: await service.conflictOperations(),
      habits: await isar.habits.where().findAll(),
      entries: await isar.habitEntrys.where().findAll(),
    );
  }

  void _refresh() => setState(() => _snapshot = _load());

  Future<void> _resolve(
    SyncOperation operation, {
    required bool keepLocal,
  }) async {
    setState(() => _busyOperation = operation.operationId);
    try {
      final service = ref.read(habitSyncServiceProvider);
      if (service.currentUid != widget.uid) {
        throw StateError('Account changed.');
      }
      await service.resolveConflict(operation, keepLocal: keepLocal);
      await service.syncHabits();
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Habit conflict: $error')));
      }
    } finally {
      if (mounted) setState(() => _busyOperation = null);
    }
  }

  String _localSummary(
    SyncOperation operation,
    List<Habit> habits,
    List<HabitEntry> entries,
  ) {
    if (operation.entityType == 'habit') {
      final row = habits
          .where((habit) => habit.syncId == operation.entityKey)
          .firstOrNull;
      return row == null ? 'Deleted on this device' : row.name;
    }
    final entry = entries
        .where((item) => item.syncId == operation.entityKey)
        .firstOrNull;
    if (entry == null) return 'Progress entry deleted on this device';
    final habit = habits.where((item) => item.id == entry.habitId).firstOrNull;
    return '${habit?.name ?? 'Habit'} · ${entry.dateString} · ${entry.status.name} · ${entry.valueCompleted}';
  }

  String _remoteSummary(SyncOperation operation) {
    if (operation.tombstone) return 'Deleted on another device';
    if (operation.entityType == 'habit') {
      return '${operation.payload['name']} · target ${operation.payload['target']}';
    }
    return '${operation.payload['dateString']} · ${operation.payload['status']} · ${operation.payload['valueCompleted']}';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _snapshot,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done ||
          !snapshot.hasData ||
          snapshot.data!.operations.isEmpty) {
        return const SizedBox.shrink();
      }
      final data = snapshot.data!;
      final groups = <String, List<SyncOperation>>{};
      for (final operation in data.operations) {
        groups
            .putIfAbsent(
              '${operation.entityType}:${operation.entityKey}',
              () => [],
            )
            .add(operation);
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Habit changes to review (${groups.length})',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Both copies are preserved. Choose which version to continue with.',
              ),
              for (final group in groups.values) ...[
                const SizedBox(height: 10),
                Text(
                  'On this device: ${_localSummary(group.first, data.habits, data.entries)}',
                ),
                for (final operation in group)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Other device: ${_remoteSummary(operation)}',
                        ),
                      ),
                      TextButton(
                        onPressed: _busyOperation == null
                            ? () => _resolve(operation, keepLocal: false)
                            : null,
                        child: const Text('Use this version'),
                      ),
                    ],
                  ),
                TextButton(
                  onPressed: _busyOperation == null
                      ? () => _resolve(group.last, keepLocal: true)
                      : null,
                  child: const Text('Keep this device’s version'),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

// ── Section header ────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  const _Section({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(
      title.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 1.5,
        fontWeight: FontWeight.w600,
        color: AppPalette.textDim,
      ),
    ),
  );
}
