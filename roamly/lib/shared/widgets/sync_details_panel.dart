// SyncDetailsPanel
// ----------------
// The full sync status: connection, last sync, pending and failed changes
// (with Retry / Discard), conflict notices, and a "Sync now" button.
// Shown in the SyncStatusBadge's bottom sheet and on the Profile screen.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/sync/sync_status.dart';

class SyncDetailsPanel extends ConsumerWidget {
  const SyncDetailsPanel({super.key, this.showTitle = true});

  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final notifier = ref.read(syncStatusProvider.notifier);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Sync', style: theme.textTheme.titleLarge),
          ),
        _InfoRow(
          icon: status.isOnline ? Icons.wifi : Icons.wifi_off,
          label: 'Connection',
          value: status.isOnline ? 'Online' : 'Offline',
        ),
        _InfoRow(
          icon: Icons.history,
          label: 'Last synced',
          value: status.lastSyncedAt == null
              ? 'Never'
              : Formatters.relative(status.lastSyncedAt!),
        ),
        _InfoRow(
          icon: Icons.cloud_upload_outlined,
          label: 'Waiting to sync',
          value: '${status.pendingCount}',
        ),
        _InfoRow(
          icon: Icons.error_outline,
          label: 'Failed',
          value: '${status.failedCount}',
        ),
        if (status.lastError != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              status.lastError!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (!status.isOnline)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Your changes are saved on this phone and will be sent '
              'automatically when you are back online.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: status.isSyncing ? null : notifier.syncNow,
          icon: const Icon(Icons.sync),
          label: Text(status.isSyncing ? 'Syncing…' : 'Sync now'),
        ),

        // ---- Changes the server rejected ----
        if (status.failedChanges.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Changes that could not be saved',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton(
                onPressed: notifier.retryFailed,
                child: const Text('Retry all'),
              ),
            ],
          ),
          for (final change in status.failedChanges)
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.error_outline,
                  color: theme.colorScheme.error,
                ),
                title: Text('${change.title} (${change.entity.label})'),
                subtitle: Text(change.error),
                trailing: IconButton(
                  tooltip: 'Discard this change',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => notifier.discardFailed(change.id),
                ),
              ),
            ),
        ],

        // ---- Conflicts resolved by keeping the server's version ----
        if (status.notices.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Changed on another device',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton(
                onPressed: notifier.dismissNotices,
                child: const Text('Dismiss'),
              ),
            ],
          ),
          for (final notice in status.notices)
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.merge_type,
                  color: theme.colorScheme.tertiary,
                ),
                title: Text(notice.title),
                subtitle: Text(
                  '${notice.message}\n${Formatters.relative(notice.time)}',
                ),
                isThreeLine: true,
              ),
            ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
