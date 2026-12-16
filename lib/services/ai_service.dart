import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../core/time_math.dart';
import '../data/repositories/activity_repository.dart';
import '../data/repositories/preset_repository.dart';
import '../models/activity.dart';
import 'secure_storage_service.dart';

/// Enum representing the active AI execution mode
enum AiExecutionMode {
  byokGeminiDirect('BYOK (Gemini Direct)'),
  serverOpenRouter('Server-Side (OpenRouter)'),
  demoFallback('Demo Mode');

  const AiExecutionMode(this.label);
  final String label;
}

// ── Tool schemas (OpenAI & Gemini function calling format) ───────────────────

const _tools = [
  {
    'type': 'function',
    'function': {
      'name': 'set_priority',
      'description':
          'Set importance level and/or deadline for an activity (for Eisenhower Matrix).',
      'parameters': {
        'type': 'object',
        'required': ['id'],
        'properties': {
          'id': {'type': 'integer'},
          'importance': {
            'type': 'integer',
            'description': '0 = low importance, 1 = high importance',
            'enum': [0, 1],
          },
          'deadline': {
            'type': 'string',
            'description': 'ISO date yyyy-MM-dd for deadline. Null to clear.',
          },
        },
      },
    },
  },
  {
    'type': 'function',
    'function': {
      'name': 'list_activities',
      'description': 'List all activities for a given date.',
      'parameters': {
        'type': 'object',
        'properties': {
          'date': {
            'type': 'string',
            'description': 'ISO date yyyy-MM-dd. Defaults to today if omitted.',
          },
        },
      },
    },
  },
  {
    'type': 'function',
    'function': {
      'name': 'create_activity',
      'description':
          'Propose a user-requested time block. Ask when the date, start time, or duration is unknown; application requires user approval.',
      'parameters': {
        'type': 'object',
        'required': [
          'title',
          'date',
          'start_hour',
          'start_minute',
          'duration_minutes',
        ],
        'properties': {
          'title': {'type': 'string'},
          'date': {'type': 'string', 'description': 'ISO date yyyy-MM-dd'},
          'start_hour': {
            'type': 'integer',
            'description': '0-23 (24h). 7=7am, 14=2pm.',
          },
          'start_minute': {
            'type': 'integer',
            'description': 'Minute of the selected hour (0-59).',
          },
          'duration_minutes': {
            'type': 'integer',
            'description':
                'Required duration in minutes; ask the user if unknown.',
          },
          'description': {'type': 'string'},
          'recurrence': {
            'type': 'string',
            'enum': ['none', 'daily', 'weekly'],
          },
        },
      },
    },
  },
  {
    'type': 'function',
    'function': {
      'name': 'update_activity',
      'description':
          'Update an existing activity. Only supply fields to change.',
      'parameters': {
        'type': 'object',
        'required': ['id'],
        'properties': {
          'id': {'type': 'integer'},
          'title': {'type': 'string'},
          'date': {'type': 'string'},
          'start_hour': {'type': 'integer'},
          'start_minute': {'type': 'integer'},
          'duration_minutes': {'type': 'integer'},
          'description': {'type': 'string'},
          'recurrence': {
            'type': 'string',
            'enum': ['none', 'daily', 'weekly'],
          },
        },
      },
    },
  },
  {
    'type': 'function',
    'function': {
      'name': 'delete_activity',
      'description': 'Delete an activity by ID.',
      'parameters': {
        'type': 'object',
        'required': ['id'],
        'properties': {
          'id': {'type': 'integer'},
        },
      },
    },
  },
];

// ── Chat message ──────────────────────────────────────────────────────────────

class ChatMessage {
  ChatMessage({
    required this.role,
    required this.text,
    this.isLoading = false,
    this.modeLabel,
  });
  final String role; // 'user' | 'model'
  final String text;
  final bool isLoading;
  final String? modeLabel;
}

class AiPendingAction {
  const AiPendingAction({required this.name, required this.arguments});

  final String name;
  final Map<String, dynamic> arguments;

  String get summary => switch (name) {
    'create_activity' =>
      '${arguments['title']} · ${arguments['date']} · ${arguments['start_hour'].toString().padLeft(2, '0')}:${arguments['start_minute'].toString().padLeft(2, '0')} · ${arguments['duration_minutes']} menit',
    'update_activity' => 'Ubah kegiatan #${arguments['id']}',
    'delete_activity' => 'Hapus kegiatan #${arguments['id']}',
    'set_priority' => 'Ubah prioritas kegiatan #${arguments['id']}',
    _ => 'Perubahan agenda',
  };
}

// ── AiService ─────────────────────────────────────────────────────────────────

class AiService {
  AiService({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required ActivityRepository activityRepo,
    required PresetRepository presetRepo,
    SecureStorageService? secureStorage,
  }) : _activityRepo = activityRepo,
       _presetRepo = presetRepo,
       _secureStorage = secureStorage ?? SecureStorageService();

  final String baseUrl;
  final String apiKey;
  final String model;
  final ActivityRepository _activityRepo;
  final PresetRepository _presetRepo;
  final SecureStorageService _secureStorage;

  // History for OpenAI format requests
  final List<Map<String, dynamic>> _history = [];
  final List<AiPendingAction> _pendingActions = [];
  bool _initialized = false;
  AiExecutionMode _activeMode = AiExecutionMode.demoFallback;

  AiExecutionMode get activeMode => _activeMode;
  List<AiPendingAction> get pendingActions =>
      List.unmodifiable(_pendingActions);

  /// Format system prompt for Persona "Aura"
  String _buildAuraSystemPrompt(
    String dateStr,
    String timeStr,
    String timezone,
    String presetList,
  ) {
    return '''Kamu adalah "Aura", seorang AI Time Secretary yang sangat empatik, hangat, efisien, dan ramah.

ATURAN PERILAKU:
1. Dengarkan tujuan dan keadaan pengguna dengan empati; bantu berpikir tanpa menghakimi.
2. Selalu sadar konteks waktu: $dateStr $timeStr (Timezone: $timezone).
3. Tanyakan informasi yang belum ada. Jangan mengarang tujuan, deadline, waktu luang, durasi, atau kebiasaan.
4. Rencanakan dari kegiatan nyata pengguna. Sisakan ruang kosong dan waktu istirahat; jangan mengisi seluruh hari dengan template.
5. Jawab ringkas dan jelas. Jangan memaksa motivasi atau nasihat jika tidak diminta.

DOKTRIN FOCUS CLOCK:
- Waktu adalah ruang untuk tujuan yang dipilih pengguna. Tampilkan satu langkah berikutnya dengan sederhana.
- Seimbangkan fokus, hubungan, gerak, hobi, pemulihan, dan ibadah sesuai konteks pengguna; jangan wajibkan semua kategori.
- Presets tersedia: $presetList.

TUJUAN JANGKA PANJANG:
- Saat pengguna bercerita tentang tujuan, pahami arti tujuan itu baginya, deadline, rutinitas tetap, energi, dan waktu yang tersedia.
- Tanyakan informasi yang belum ada. Jangan menganggap contoh tujuan sebagai tujuan pengguna.
- Tawarkan usulan waktu terlebih dahulu. Perubahan agenda baru diterapkan setelah pengguna menyetujuinya.

PANGGILAN TOOL AUTOMATION:
- list_activities: untuk melihat jadwal aktif.
- create_activity: untuk menambah kegiatan/time-block.
- update_activity: untuk menggeser/mengubah jadwal.
- delete_activity: untuk menghapus jadwal.
- set_priority: untuk mengatur Eisenhower Matrix.
- create_activity, update_activity, delete_activity, set_priority: siapkan usulan, jangan terapkan sebelum persetujuan pengguna.
''';
  }

  Future<void> _ensureInit() async {
    if (_initialized) return;
    final now = DateTime.now();
    final timezone = DateTime.now().timeZoneName;
    final presets = await _presetRepo.getAll();
    final presetList = presets.isEmpty
        ? 'tidak ada'
        : presets
              .asMap()
              .entries
              .map((e) => '${e.key + 1}. "${e.value.name}"')
              .join(', ');
    final dateStr = _fmtDate(now);
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final systemPrompt = _buildAuraSystemPrompt(
      dateStr,
      timeStr,
      timezone,
      presetList,
    );

    _history.add({'role': 'system', 'content': systemPrompt});
    _initialized = true;
  }

  /// Send message via Hybrid Architecture (BYOK Gemini SDK or Server-Side Fallback)
  Future<String> send(String userMessage) async {
    await _ensureInit();
    _history.add({'role': 'user', 'content': userMessage});

    if (_pendingActions.isNotEmpty) {
      final choice = userMessage.trim().toLowerCase();
      if (const {
        'setuju',
        'terapkan',
        'terapkan usulan',
        'terapkan jadwal',
        'iya',
        'ya',
        'oke',
        'ok',
        'gas',
      }.contains(choice)) {
        return applyPendingActions(approved: true);
      }
      if (const {
        'batal',
        'jangan',
        'tidak',
        'nggak',
        'enggak',
        'no',
      }.contains(choice)) {
        return applyPendingActions(approved: false);
      }
      _pendingActions.clear();
    }

    final userGeminiKey = (await _secureStorage.getGeminiApiKey()) ?? apiKey;

    // Determine Mode
    if (userGeminiKey.isNotEmpty && userGeminiKey.startsWith('AIza')) {
      _activeMode = AiExecutionMode.byokGeminiDirect;
      try {
        return await _sendGeminiDirect(userGeminiKey);
      } catch (e) {
        // Fallback to server side if BYOK fails
        _activeMode = AiExecutionMode.serverOpenRouter;
        return await _sendServerFallback(userMessage);
      }
    } else {
      _activeMode = AiExecutionMode.serverOpenRouter;
      return await _sendServerFallback(userMessage);
    }
  }

  // ── Mode 1: BYOK Client-Side via Google Generative AI SDK ────────────────
  Future<String> _sendGeminiDirect(String geminiKey) async {
    final selectedModel = model.trim().isEmpty ? 'gemini-2.5-flash' : model;
    return _runAgent(
      'https://generativelanguage.googleapis.com/v1beta/openai',
      geminiKey,
      selectedModel,
    );
  }

  // ── Mode 2: Server-Side Fallback via OpenRouter / Backend ─────────────────
  Future<String> _sendServerFallback(String userMessage) async {
    final serverUrl = await _secureStorage.getBackendServerUrl();
    final openRouterKey = await _secureStorage.getOpenRouterKey();

    final hasUserKey =
        (openRouterKey?.isNotEmpty ?? false) || apiKey.trim().isNotEmpty;
    if (hasUserKey) {
      try {
        return await _callOpenRouterDirect(openRouterKey);
      } catch (_) {
        // Try the configured server if the user's selected provider is unavailable.
      }
    }

    // The custom server provides read-only chat when no user API key is set.
    try {
      final uri = Uri.parse('$serverUrl/api/chat/secretary');
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'messages': _history,
              'userMessage': userMessage,
              'mutationPolicy': 'propose_only',
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final reply =
            (data['reply'] as String?)?.trim() ??
            'Siap, Aura sudah memproses jadwal Anda.';
        _history.add({'role': 'assistant', 'content': reply});
        return reply;
      }
    } catch (_) {
      // Server offline or not reached, try direct OpenRouter HTTP if available
    }

    // Final provider fallback; without a key this returns setup guidance.
    return await _callOpenRouterDirect(openRouterKey);
  }

  Future<String> _callOpenRouterDirect(String? openRouterKey) async {
    const demoUrl = String.fromEnvironment(
      'DEMO_AI_URL',
      defaultValue: 'https://generativelanguage.googleapis.com/v1beta/openai',
    );
    const demoKey = String.fromEnvironment('DEMO_AI_KEY');
    const demoModel = String.fromEnvironment(
      'DEMO_AI_MODEL',
      defaultValue: 'gemini-2.5-flash',
    );

    final effectiveKey = (openRouterKey != null && openRouterKey.isNotEmpty)
        ? openRouterKey
        : (apiKey.isNotEmpty ? apiKey : demoKey);
    final effectiveUrl = (openRouterKey != null && openRouterKey.isNotEmpty)
        ? 'https://openrouter.ai/api/v1'
        : (apiKey.isNotEmpty ? baseUrl : demoUrl);
    final effectiveModel = model.isNotEmpty
        ? model
        : (openRouterKey != null && openRouterKey.isNotEmpty
              ? 'google/gemini-2.0-flash-exp:free'
              : demoModel);

    if (effectiveKey.isEmpty) {
      return 'Halo! Aura siap membantu. Silakan masukkan GEMINI_API_KEY Anda di Settings untuk mode BYOK, atau nyalakan Server Backend OpenRouter.';
    }

    return _runAgent(effectiveUrl, effectiveKey, effectiveModel);
  }

  Future<String> _runAgent(String url, String key, String modelName) async {
    if (key.isEmpty) {
      return 'Tambahkan API key di Pengaturan untuk menghubungkan model AI.';
    }

    // Agentic loop
    for (int loop = 0; loop < 5; loop++) {
      final response = await _callOpenAiFormatApi(url, key, modelName);
      final choice = response['choices'][0];
      final msg = choice['message'] as Map<String, dynamic>;

      _history.add(msg);

      final toolCalls = msg['tool_calls'] as List?;
      if (toolCalls == null || toolCalls.isEmpty) {
        return (msg['content'] as String?)?.trim() ??
            'Aura siap mendampingi waktu Anda.';
      }

      for (final tc in toolCalls) {
        final name = tc['function']['name'] as String;
        final args =
            jsonDecode(tc['function']['arguments'] as String)
                as Map<String, dynamic>;
        final requiresApproval = _isMutatingTool(name);
        final proposalLimitReached = _pendingActions.length >= 12;
        if (requiresApproval && !proposalLimitReached) {
          _pendingActions.add(AiPendingAction(name: name, arguments: args));
        }
        final result = requiresApproval
            ? {
                'status': proposalLimitReached
                    ? 'approval_limit_reached'
                    : 'waiting_for_user_approval',
              }
            : await _executeTool(name, args);
        _history.add({
          'role': 'tool',
          'tool_call_id': tc['id'],
          'content': jsonEncode(result),
        });
      }
      if (_pendingActions.isNotEmpty) {
        final proposal = _pendingProposalText();
        _history.add({'role': 'assistant', 'content': proposal});
        return proposal;
      }
    }

    return 'Proses penjadwalan selesais.';
  }

  Future<Map<String, dynamic>> _callOpenAiFormatApi(
    String url,
    String key,
    String modelName, {
    bool includeTools = true,
  }) async {
    final uri = Uri.parse('$url/chat/completions');
    final body = jsonEncode({
      'model': modelName,
      'messages': _history,
      if (includeTools) 'tools': _tools,
      if (includeTools) 'tool_choice': 'auto',
    });

    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $key',
        if (url.contains('openrouter'))
          'HTTP-Referer': 'https://focusclock.app',
      },
      body: body,
    );

    if ((resp.statusCode == 400 || resp.statusCode == 422) && includeTools) {
      return _callOpenAiFormatApi(url, key, modelName, includeTools: false);
    }
    if (resp.statusCode != 200) {
      throw Exception('API ${resp.statusCode}: ${resp.body}');
    }
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  // ── Tool executor ─────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _executeTool(
    String name,
    Map<String, dynamic> args,
  ) async {
    try {
      return switch (name) {
        'list_activities' => await _listActivities(args),
        'create_activity' => await _createActivity(args),
        'update_activity' => await _updateActivity(args),
        'delete_activity' => await _deleteActivity(args),
        'set_priority' => await _setPriority(args),
        _ => {'error': 'Unknown tool: $name'},
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  bool _isMutatingTool(String name) => const {
    'create_activity',
    'update_activity',
    'delete_activity',
    'set_priority',
  }.contains(name);

  String _pendingProposalText() {
    return [
      'Usulan perubahan agenda:',
      ..._pendingActions.map((action) => '• ${action.summary}'),
      '',
      'Terapkan?',
    ].join('\n');
  }

  Future<String> applyPendingActions({required bool approved}) async {
    final actions = List<AiPendingAction>.of(_pendingActions);
    _pendingActions.clear();
    if (!approved) {
      const reply = 'Usulan dibatalkan. Tidak ada perubahan agenda.';
      _history.add({'role': 'assistant', 'content': reply});
      return reply;
    }

    final createOnly = actions.every(
      (action) => action.name == 'create_activity',
    );
    final createdIds = <int>[];
    if (createOnly) {
      for (final action in actions) {
        final result = await _executeTool(action.name, action.arguments);
        if (result['success'] != true) {
          for (final id in createdIds.reversed) {
            final activity = await _activityRepo.get(id);
            if (activity != null) await _activityRepo.deleteGroupOf(activity);
          }
          final error = result['error'] ?? 'usulan tidak dapat disimpan';
          final reply =
              'Tidak ada blok yang diterapkan. Perbaiki usulan ini dulu: $error';
          _history.add({'role': 'assistant', 'content': reply});
          return reply;
        }
        createdIds.add((result['id'] as num).toInt());
      }
      final reply = actions.isEmpty
          ? 'Tidak ada perubahan agenda.'
          : 'Jadwal diterapkan: ${actions.length} blok.';
      _history.add({'role': 'assistant', 'content': reply});
      return reply;
    }

    final results = <String>[];
    for (final action in actions) {
      final result = await _executeTool(action.name, action.arguments);
      if (result['success'] == true) {
        results.add(action.summary);
      } else {
        results.add('${action.summary} — ${result['error'] ?? 'gagal'}');
      }
    }
    final reply = results.isEmpty
        ? 'Tidak ada perubahan agenda.'
        : 'Agenda diperbarui:\n${results.map((line) => '• $line').join('\n')}';
    _history.add({'role': 'assistant', 'content': reply});
    return reply;
  }

  Future<Map<String, dynamic>> _listActivities(
    Map<String, dynamic> args,
  ) async {
    final dateStr = args['date'] as String?;
    final date = dateStr != null ? DateTime.parse(dateStr) : DateTime.now();
    final activities = await _activityRepo.getByDate(dateOnly(date));
    return {
      'activities': activities
          .map(
            (a) => {
              'id': a.id,
              'title': a.title,
              'date': _fmtDate(a.date),
              'start': _fmtTime(a.ampmHalf, a.startMinute),
              'end': _fmtTime(a.ampmHalf, a.endMinute),
              'description': a.description,
              'recurrence': a.recurrence,
            },
          )
          .toList(),
    };
  }

  Future<int> _createSpan({
    required String title,
    required DateTime date,
    required int startHour,
    required int startMin,
    required int durationMinutes,
    String description = '',
    String recurrence = 'none',
    int colorValue = 0xFFFFD700,
  }) async {
    final startDt = DateTime(
      date.year,
      date.month,
      date.day,
      startHour,
      startMin,
    );
    final endDt = startDt.add(Duration(minutes: durationMinutes));
    final segments = splitSpan(startDt, endDt);
    final groupId = segments.length > 1 ? const Uuid().v4() : null;

    for (final s in segments) {
      final conflicts = await _activityRepo.getConflicting(
        s.date,
        s.half,
        s.start,
        s.end,
      );
      if (conflicts.isNotEmpty) {
        final c = conflicts.first;
        final cStart = _fmtTime(c.ampmHalf, c.startMinute);
        final cEnd = _fmtTime(c.ampmHalf, c.endMinute);
        throw Exception(
          'Waktu bentrok dengan "${c.title}" ($cStart\u2013$cEnd).',
        );
      }
    }

    final now = DateTime.now();
    final acts = [
      for (final s in segments)
        Activity()
          ..title = title
          ..startMinute = s.start
          ..endMinute = s.end
          ..ampmHalf = s.half
          ..date = s.date
          ..groupId = groupId
          ..description = description
          ..recurrence = recurrence
          ..colorValue = colorValue
          ..createdAt = now
          ..updatedAt = now,
    ];
    if (acts.length == 1) return _activityRepo.upsert(acts.first);
    await _activityRepo.replaceSpan(
      original: Activity()..title = title,
      segments: acts,
    );
    return acts.first.id;
  }

  Future<Map<String, dynamic>> _createActivity(
    Map<String, dynamic> args,
  ) async {
    final title = args['title'] as String;
    final dateStr = args['date'] as String;
    final startHour = (args['start_hour'] as num).toInt();
    final startMin = (args['start_minute'] as num).toInt();
    final duration = (args['duration_minutes'] as num).toInt();
    final description = args['description'] as String? ?? '';
    final recurrence = args['recurrence'] as String? ?? 'none';
    if (title.trim().isEmpty ||
        startHour < 0 ||
        startHour > 23 ||
        startMin < 0 ||
        startMin > 59 ||
        duration < 5 ||
        duration > 720) {
      throw ArgumentError('Isi kegiatan, waktu, dan durasi yang valid.');
    }

    final id = await _createSpan(
      title: title,
      date: DateTime.parse(dateStr),
      startHour: startHour,
      startMin: startMin,
      durationMinutes: duration,
      description: description,
      recurrence: recurrence,
    );
    return {'success': true, 'id': id, 'title': title};
  }

  Future<Map<String, dynamic>> _updateActivity(
    Map<String, dynamic> args,
  ) async {
    final id = (args['id'] as num).toInt();
    final existing = await _activityRepo.get(id);
    if (existing == null) return {'error': 'Activity $id not found'};

    if (args['title'] != null) existing.title = args['title'] as String;
    if (args['description'] != null) {
      existing.description = args['description'] as String;
    }
    if (args['recurrence'] != null) {
      existing.recurrence = args['recurrence'] as String;
    }
    if (args['date'] != null) {
      existing.date = dateOnly(DateTime.parse(args['date'] as String));
    }

    final timeChanged =
        args['start_hour'] != null ||
        args['start_minute'] != null ||
        args['duration_minutes'] != null;
    if (!timeChanged) {
      await _activityRepo.upsert(existing);
      return {'success': true, 'id': id};
    }

    final h = args['start_hour'] != null
        ? (args['start_hour'] as num).toInt()
        : (existing.ampmHalf == AmPmHalf.pm ? 12 : 0) +
              existing.startMinute ~/ 60;
    final m = args['start_minute'] != null
        ? (args['start_minute'] as num).toInt()
        : existing.startMinute % 60;

    int dur;
    if (args['duration_minutes'] != null) {
      dur = (args['duration_minutes'] as num).toInt();
    } else if (existing.groupId != null) {
      final group = await _activityRepo.getGroup(existing.groupId!);
      dur = group.fold(0, (s, g) => s + g.endMinute - g.startMinute);
    } else {
      dur = existing.endMinute - existing.startMinute;
    }

    final startDt = DateTime(
      existing.date.year,
      existing.date.month,
      existing.date.day,
      h,
      m,
    );
    final segments = splitSpan(startDt, startDt.add(Duration(minutes: dur)));
    final groupId = segments.length > 1
        ? (existing.groupId ?? const Uuid().v4())
        : null;

    for (final s in segments) {
      final conflicts = await _activityRepo.getConflicting(
        s.date,
        s.half,
        s.start,
        s.end,
        excludeId: id,
      );
      if (conflicts.isNotEmpty) {
        final c = conflicts.first;
        final cStart = _fmtTime(c.ampmHalf, c.startMinute);
        final cEnd = _fmtTime(c.ampmHalf, c.endMinute);
        throw Exception(
          'Waktu bentrok dengan "${c.title}" ($cStart\u2013$cEnd).',
        );
      }
    }

    final now = DateTime.now();
    await _activityRepo.replaceSpan(
      original: existing,
      segments: [
        for (final s in segments)
          Activity()
            ..title = existing.title
            ..presetId = existing.presetId
            ..iconKey = existing.iconKey
            ..startMinute = s.start
            ..endMinute = s.end
            ..ampmHalf = s.half
            ..date = s.date
            ..groupId = groupId
            ..description = existing.description
            ..recurrence = existing.recurrence
            ..colorValue = existing.colorValue
            ..importance = existing.importance
            ..deadline = existing.deadline
            ..createdAt = existing.createdAt
            ..updatedAt = now,
      ],
    );
    return {'success': true, 'id': id};
  }

  Future<Map<String, dynamic>> _deleteActivity(
    Map<String, dynamic> args,
  ) async {
    final id = (args['id'] as num).toInt();
    final ok = await _activityRepo.delete(id);
    return {'success': ok, 'id': id};
  }

  Future<Map<String, dynamic>> _setPriority(Map<String, dynamic> args) async {
    final id = (args['id'] as num).toInt();
    final existing = await _activityRepo.get(id);
    if (existing == null) return {'error': 'Activity $id not found'};

    if (args['importance'] != null) {
      await _activityRepo.setImportance(
        existing,
        (args['importance'] as num).toInt(),
      );
    }
    if (args.containsKey('deadline')) {
      final dl = args['deadline'] as String?;
      await _activityRepo.setDeadline(
        existing,
        dl != null ? DateTime.parse(dl) : null,
      );
    }
    return {'success': true, 'id': id};
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtTime(AmPmHalf half, int relMin) {
    final h = (half == AmPmHalf.pm ? 12 : 0) + relMin ~/ 60;
    final m = relMin % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  void reset() {
    _history.clear();
    _pendingActions.clear();
    _initialized = false;
  }
}
