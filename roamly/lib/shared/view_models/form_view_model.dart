import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';

class SaveState {
  const SaveState({this.isSaving = false, this.errorMessage});

  final bool isSaving;
  final String? errorMessage;
}

abstract class FormViewModel extends Notifier<SaveState> {
  @override
  SaveState build() => const SaveState();

  /// Runs [action] with the saving flag on. Returns true when it succeeded.
  Future<bool> runSave(Future<void> Function() action) async {
    if (state.isSaving) return false; // ignore double taps
    state = const SaveState(isSaving: true);
    try {
      await action();
      if (ref.mounted) state = const SaveState();
      return true;
    } on AppException catch (e) {
      if (ref.mounted) state = SaveState(errorMessage: e.message);
      return false;
    } catch (_) {
      if (ref.mounted) {
        state = const SaveState(
          errorMessage: 'Could not save. Please try again.',
        );
      }
      return false;
    }
  }
}
