// View model for the journal form (create, edit, delete).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/journal_entry.dart';
import '../../shared/view_models/form_view_model.dart';

class JournalFormViewModel extends FormViewModel {
  Future<bool> save({
    required String tripId,
    JournalEntry? existing,
    required String body,
    required Mood? mood,
    required String? stopId,
  }) {
    final repo = ref.read(journalRepositoryProvider);

    return runSave(() async {
      if (existing == null) {
        // The entry date is "now", set by the repository.
        await repo.createEntry(
          tripId: tripId,
          body: body,
          mood: mood,
          stopId: stopId,
        );
      } else {
        // Editing keeps the original entry date.
        await repo.updateEntry(
          existing.copyWith(
            body: body.trim(),
            mood: () => mood,
            stopId: () => stopId,
          ),
        );
      }
    });
  }

  Future<bool> delete(String id) =>
      runSave(() => ref.read(journalRepositoryProvider).deleteEntry(id));
}

final journalFormViewModelProvider =
    NotifierProvider.autoDispose<JournalFormViewModel, SaveState>(
      JournalFormViewModel.new,
    );
