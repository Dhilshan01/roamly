// Read-only providers for the packing list (from the local database).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/packing_item.dart';

/// The packing items of one trip, sorted by category, then name.
final tripPackingProvider = StreamProvider.family<List<PackingItem>, String>(
  (ref, tripId) => ref.watch(packingRepositoryProvider).watchItems(tripId),
);

/// Every packing item of every trip (dashboard).
final allPackingProvider = StreamProvider<List<PackingItem>>(
  (ref) => ref.watch(packingRepositoryProvider).watchAllItems(),
);
