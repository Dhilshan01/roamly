// View model for the trip form (create and edit).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/trip.dart';
import '../../shared/view_models/form_view_model.dart';

class TripFormViewModel extends FormViewModel {
  /// Creates a new trip, or saves changes to [existing]. Returns the trip id
  /// on success, null on failure (the error is in state.errorMessage).
  Future<String?> save({
    Trip? existing,
    required String title,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required double budget,
    required String currency,
  }) async {
    final repo = ref.read(tripRepositoryProvider);
    String? id = existing?.id;
    final ok = await runSave(() async {
      if (existing == null) {
        final trip = await repo.createTrip(
          title: title,
          destination: destination,
          startDate: startDate,
          endDate: endDate,
          budget: budget,
          currency: currency,
        );
        id = trip.id;
      } else {
        await repo.updateTrip(
          existing.copyWith(
            title: title.trim(),
            destination: destination.trim(),
            startDate: startDate,
            endDate: endDate,
            budget: budget,
            currency: currency,
          ),
        );
      }
    });
    return ok ? id : null;
  }
}

final tripFormViewModelProvider =
    NotifierProvider.autoDispose<TripFormViewModel, SaveState>(
      TripFormViewModel.new,
    );
