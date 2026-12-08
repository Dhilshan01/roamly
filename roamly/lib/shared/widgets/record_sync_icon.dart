// A tiny icon showing the sync state of ONE record (used on list rows):
//   pending  -> cloud with an arrow: saved on the phone, not on the server yet
//   conflict -> warning: changed on another device, the server copy was kept
//   synced   -> nothing (or a small tick when [showSynced] is true)

import 'package:material_ui/material_ui.dart';

import '../../domain/models/record_sync_status.dart';

class RecordSyncIcon extends StatelessWidget {
  const RecordSyncIcon({
    super.key,
    required this.status,
    this.showSynced = false,
    this.size = 18,
  });

  final RecordSyncStatus status;
  final bool showSynced;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData? icon, Color color, String tooltip) = switch (status) {
      RecordSyncStatus.pending => (
        Icons.cloud_upload_outlined,
        scheme.tertiary,
        'Waiting to sync',
      ),
      RecordSyncStatus.conflict => (
        Icons.warning_amber_rounded,
        Colors.orange,
        'Changed on another device',
      ),
      RecordSyncStatus.synced => (
        showSynced ? Icons.cloud_done_outlined : null,
        scheme.outline,
        'Synced',
      ),
    };
    if (icon == null) return const SizedBox.shrink();
    return Tooltip(
      message: tooltip,
      child: Icon(icon, size: size, color: color, semanticLabel: tooltip),
    );
  }
}
