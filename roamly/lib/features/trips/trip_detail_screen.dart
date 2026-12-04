import 'package:material_ui/material_ui.dart';

/// Details of one trip. The router passes in the id taken from the URL.
class TripDetailScreen extends StatelessWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Trip: $tripId')),
      body: const Center(
        child: Text('Itinerary, expenses, journal, packing go here'),
      ),
    );
  }
}
