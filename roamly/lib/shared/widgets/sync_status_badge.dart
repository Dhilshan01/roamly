// SyncStatusBadge (custom component)
// ----------------------------------
// A small icon + label shown in app bars that tells the user, at a glance,
// whether their data is safely on the server:
//
//   ✓ Synced        everything is on the server
//   ↻ Syncing       a sync is running
//   ⇡ Pending (n)   n changes are waiting to be sent
//   ☁ Offline       the server can't be reached; changes are kept on the phone
//   ! Sync error    a change was rejected, or the last sync failed
//
// Tapping it opens a bottom sheet with the details (SyncDetailsPanel) and a
// "Sync now" button. It reads syncStatusProvider, so it updates by itself.
//
// Usage: AppBar(actions: [SyncStatusBadge()])

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/sync/sync_status.dart';
import 'sync_details_panel.dart';

class SyncStatusBadge extends ConsumerWidget {
  const SyncStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final scheme = Theme.of(context).colorScheme;

    final (IconData icon, String label, Color color) = switch (status.badge) {
      SyncBadgeState.synced => (
        Icons.cloud_done_outlined,
        'Synced',
        scheme.primary,
      ),
      SyncBadgeState.syncing => (Icons.sync, 'Syncing', scheme.primary),
      SyncBadgeState.pending => (
        Icons.cloud_upload_outlined,
        'Pending (${status.pendingCount})',
        scheme.tertiary,
      ),
      SyncBadgeState.offline => (
        Icons.cloud_off_outlined,
        'Offline',
        scheme.outline,
      ),
      SyncBadgeState.error => (
        Icons.sync_problem_outlined,
        'Sync error',
        scheme.error,
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        label: 'Sync status: $label. Tap for details.',
        excludeSemantics: true,
        child: Material(
          color: color.withValues(alpha: 0.12),
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => showSyncDetailsSheet(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (status.badge == SyncBadgeState.syncing)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  else
                    Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: color, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the sync details in a bottom sheet.
Future<void> showSyncDetailsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: const SyncDetailsPanel(),
      ),
    ),
  );
}
