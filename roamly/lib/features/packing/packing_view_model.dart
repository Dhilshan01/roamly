// View model for the packing tab: add, tick / untick, edit and delete items.
// Every method goes through runSave(), so a failure (e.g. the item was
// deleted by a sync meanwhile) ends up in state.errorMessage for the screen.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/repository_providers.dart';
import '../../domain/models/packing_item.dart';
import '../../shared/view_models/form_view_model.dart';

class PackingViewModel extends FormViewModel {
  Future<bool> add({
    required String tripId,
    required String name,
    required PackingCategory category,
  }) => runSave(
    () => ref
        .read(packingRepositoryProvider)
        .createItem(tripId: tripId, name: name, category: category),
  );

  /// Sent to the server as a PATCH with only is_packed.
  Future<bool> toggle(String id) =>
      runSave(() => ref.read(packingRepositoryProvider).togglePacked(id));

  Future<bool> edit(
    PackingItem item, {
    required String name,
    required PackingCategory category,
  }) => runSave(
    () => ref
        .read(packingRepositoryProvider)
        .updateItem(item.copyWith(name: name.trim(), category: category)),
  );

  Future<bool> delete(String id) =>
      runSave(() => ref.read(packingRepositoryProvider).deleteItem(id));
}

final packingViewModelProvider =
    NotifierProvider.autoDispose<PackingViewModel, SaveState>(
      PackingViewModel.new,
    );
