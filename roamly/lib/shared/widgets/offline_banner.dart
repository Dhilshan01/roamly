// OfflineBanner
// -------------
// A thin strip shown while the phone has no connection, so the user knows
// their changes are kept on the phone and will be sent later. It takes no
// space at all when online.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/sync/sync_status.dart';

class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final scheme = Theme.of(context).colorScheme;
    final pending = status.pendingCount;

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      child: status.isOnline
          ? const SizedBox(width: double.infinity)
          : Semantics(
              liveRegion: true, // announced by screen readers when it appears
              child: Container(
                width: double.infinity,
                color: scheme.inverseSurface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off,
                      size: 18,
                      color: scheme.onInverseSurface,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pending == 0
                            ? "You're offline. Changes are saved on this phone."
                            : "You're offline. $pending "
                                  "change${pending == 1 ? '' : 's'} will sync "
                                  'when you reconnect.',
                        style: TextStyle(color: scheme.onInverseSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
