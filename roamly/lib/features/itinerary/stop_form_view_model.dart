// View model for the stop form (create, edit, delete).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/stop.dart';
import '../../shared/view_models/form_view_model.dart';

class StopFormViewModel extends FormViewModel {
  /// Creates a stop, or saves changes to [existing]. Empty optional fields
  /// are stored as null (like the backend).
  Future<bool> save({
    required String tripId,
    Stop? existing,
    required int dayNo,
    required String title,
    required String location,
    required String? startTime,
    required String notes,
  }) {
    final repo = ref.read(stopRepositoryProvider);
    final cleanLocation = location.trim().isEmpty ? null : location.trim();
    final cleanNotes = notes.trim().isEmpty ? null : notes.trim();

    return runSave(() async {
      if (existing == null) {
        await repo.createStop(
          tripId: tripId,
          dayNo: dayNo,
          title: title,
          location: cleanLocation,
          startTime: startTime,
          notes: cleanNotes,
        );
      } else {
        await repo.updateStop(
          existing.copyWith(
            dayNo: dayNo,
            title: title.trim(),
            location: () => cleanLocation,
            startTime: () => startTime,
            notes: () => cleanNotes,
          ),
        );
      }
    });
  }

  Future<bool> delete(String stopId) =>
      runSave(() => ref.read(stopRepositoryProvider).deleteStop(stopId));
}

final stopFormViewModelProvider =
    NotifierProvider.autoDispose<StopFormViewModel, SaveState>(
      StopFormViewModel.new,
    );
