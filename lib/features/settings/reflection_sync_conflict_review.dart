import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/sync_operation.dart';
import '../../providers/sadar_providers.dart';
import '../../services/reflection_sync_service.dart';

class ReflectionSyncConflictReview extends ConsumerStatefulWidget {
  const ReflectionSyncConflictReview({super.key});

  @override
  ConsumerState<ReflectionSyncConflictReview> createState() =>
      _ReflectionSyncConflictReviewState();
}

class _ReflectionSyncConflictReviewState
    extends ConsumerState<ReflectionSyncConflictReview> {
  late Future<List<SyncOperation>> _conflicts = _load();
  bool _busy = false;

  Future<List<SyncOperation>> _load() =>
      ref.read(reflectionSyncServiceProvider).conflictOperations();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SyncOperation>>(
    future: _conflicts,
    builder: (context, snapshot) {
      final grouped = <String, List<SyncOperation>>{};
      for (final operation in snapshot.data ?? const <SyncOperation>[]) {
        grouped.putIfAbsent(operation.entityKey, () => []).add(operation);
      }
      if (grouped.isEmpty) return const SizedBox.shrink();
      return Column(
        children: [
          for (final entry in grouped.entries)
            Card(
              child: ExpansionTile(
                title: Text('Reflection ${entry.key}'),
                subtitle: const Text(
                  'Versions differ. Choose which one to keep.',
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  FutureBuilder(
                    future: ref
                        .read(sadarRepoProvider)
                        .getDailyReflection(entry.key),
                    builder: (context, snapshot) => Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'On this device\n${_reflectionText(snapshot.data?.proudOfToday, snapshot.data?.note)}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final operation in entry.value)
                    _ConflictVersion(
                      operation: operation,
                      onUse: _busy ? null : () => _resolve(operation, false),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy
                          ? null
                          : () => _resolve(entry.value.first, true),
                      child: const Text('Keep this device'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Future<void> _resolve(SyncOperation selected, bool keepLocal) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(reflectionSyncServiceProvider)
          .resolveConflict(selected, keepLocal: keepLocal);
      setState(() => _conflicts = _load());
      await ref.read(reflectionSyncServiceProvider).syncReflections();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not resolve reflection: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _ConflictVersion extends StatelessWidget {
  const _ConflictVersion({required this.operation, required this.onUse});
  final SyncOperation operation;
  final VoidCallback? onUse;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Saved version'),
        const SizedBox(height: 4),
        Text(
          operation.tombstone
              ? 'This version deleted the reflection.'
              : _reflectionText(
                  operation.payload['proudOfToday'] as String?,
                  operation.payload['note'] as String?,
                ),
        ),
        TextButton(onPressed: onUse, child: const Text('Use this version')),
      ],
    ),
  );
}

String _reflectionText(String? proud, String? note) => [
  if (proud?.isNotEmpty == true) proud!,
  if (note?.isNotEmpty == true) note!,
].join('\n\n');
