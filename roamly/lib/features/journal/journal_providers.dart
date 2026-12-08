// Read-only providers for journal entries (from the local database).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/journal_entry.dart';

/// The journal entries of one trip, newest first.
final tripJournalProvider = StreamProvider.family<List<JournalEntry>, String>(
  (ref, tripId) => ref.watch(journalRepositoryProvider).watchEntries(tripId),
);

/// Every journal entry of every trip (dashboard).
final allJournalProvider = StreamProvider<List<JournalEntry>>(
  (ref) => ref.watch(journalRepositoryProvider).watchAllEntries(),
);
