import 'package:material_ui/material_ui.dart';

/// Home tab. Placeholder until the dashboard is built in lesson 9.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roamly')),
      body: const Center(child: Text('Dashboard coming in lesson 9')),
    );
  }
}
