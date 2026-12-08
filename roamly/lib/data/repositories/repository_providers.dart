// Riverpod providers for the five data repositories.
//
// Each repository is itself a provider built from the database provider, so
// tests can override appDatabaseProvider with an in-memory database (or
// override a repository directly with a fake).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/app_database.dart';
import '../sync/sync_service.dart';
import 'expense_repository.dart';
import 'journal_repository.dart';
import 'packing_repository.dart';
import 'stop_repository.dart';
import 'trip_repository.dart';

/// What to do after every local write: schedule a sync ~2 seconds later.
final onLocalChangeProvider = Provider<void Function()>(
  (ref) =>
      () => ref.read(syncServiceProvider).scheduleSync(),
);

final tripRepositoryProvider = Provider<TripRepository>(
  (ref) => TripRepository(
    ref.watch(appDatabaseProvider),
    onLocalChange: ref.watch(onLocalChangeProvider),
  ),
);

final stopRepositoryProvider = Provider<StopRepository>(
  (ref) => StopRepository(
    ref.watch(appDatabaseProvider),
    onLocalChange: ref.watch(onLocalChangeProvider),
  ),
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepository(
    ref.watch(appDatabaseProvider),
    onLocalChange: ref.watch(onLocalChangeProvider),
  ),
);

final journalRepositoryProvider = Provider<JournalRepository>(
  (ref) => JournalRepository(
    ref.watch(appDatabaseProvider),
    onLocalChange: ref.watch(onLocalChangeProvider),
  ),
);

final packingRepositoryProvider = Provider<PackingRepository>(
  (ref) => PackingRepository(
    ref.watch(appDatabaseProvider),
    onLocalChange: ref.watch(onLocalChangeProvider),
  ),
);
