import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Trips tab. Placeholder: later it will list the user's trips.
class TripsScreen extends StatelessWidget {
  const TripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My trips')),
      body: Center(
        child: FilledButton(
          // Navigate by URL. go_router matches /trips/:tripId and puts
          // "demo-trip" in state.pathParameters['tripId'].
          onPressed: () => context.go('/trips/demo-trip'),
          child: const Text('Open a demo trip'),
        ),
      ),
    );
  }
}
