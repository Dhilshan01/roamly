// Read-only providers for itinerary stops (from the local database).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/stop.dart';

/// The stops of one trip, in itinerary order (day, then time).
final tripStopsProvider = StreamProvider.family<List<Stop>, String>(
  (ref, tripId) => ref.watch(stopRepositoryProvider).watchStops(tripId),
);

/// Every stop of every trip (dashboard).
final allStopsProvider = StreamProvider<List<Stop>>(
  (ref) => ref.watch(stopRepositoryProvider).watchAllStops(),
);
