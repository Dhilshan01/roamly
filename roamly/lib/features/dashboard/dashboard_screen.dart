import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/sync_status_badge.dart';

/// Home tab. Placeholder until the dashboard is built in phase 10.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Roamly'),
        actions: const [SyncStatusBadge()],
      ),
      body: const Center(child: Text('Dashboard coming in phase 10')),
    );
  }
}
