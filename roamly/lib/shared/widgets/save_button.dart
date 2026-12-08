// SaveButton
// ----------
// The big button at the bottom of every form. While the view model is
// saving it is disabled and shows a small spinner instead of the tick, so
// the user can see something is happening and can't save twice.

import 'package:material_ui/material_ui.dart';

class SaveButton extends StatelessWidget {
  const SaveButton({
    super.key,
    required this.label,
    required this.isSaving,
    required this.onPressed,
  });

  final String label;
  final bool isSaving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        onPressed: isSaving ? null : onPressed,
        icon: isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.check),
        label: Text(label),
      ),
    );
  }
}
