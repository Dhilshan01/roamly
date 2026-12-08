// Bottom sheet to rename an item, move it to another category or delete it.
// Opened with a long press on an item.

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/validators.dart';
import '../../../domain/models/packing_item.dart';
import '../../../shared/category_styles.dart';
import '../../../shared/widgets/app_text_field.dart';

/// What the user chose in the sheet.
sealed class EditItemResult {}

class SaveItem extends EditItemResult {
  SaveItem(this.name, this.category);
  final String name;
  final PackingCategory category;
}

class DeleteItem extends EditItemResult {}

/// Shows the sheet; returns null if it was dismissed.
Future<EditItemResult?> showEditItemSheet(
  BuildContext context,
  PackingItem item,
) => showModalBottomSheet<EditItemResult>(
  context: context,
  useRootNavigator: true, // covers the bottom navigation bar too
  isScrollControlled: true, // lets the sheet move up above the keyboard
  showDragHandle: true,
  builder: (_) => _EditItemSheet(item: item),
);

class _EditItemSheet extends StatefulWidget {
  const _EditItemSheet({required this.item});

  final PackingItem item;

  @override
  State<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends State<_EditItemSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.item.name,
  );
  late PackingCategory _category = widget.item.category;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, SaveItem(_name.text.trim(), _category));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keeps the sheet above the on-screen keyboard.
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Edit item', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            AppTextField(
              controller: _name,
              label: 'Name',
              textCapitalization: TextCapitalization.sentences,
              validator: Validators.combine([
                Validators.required('Name is required'),
                Validators.maxLength(100),
              ]),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in PackingCategory.values)
                  ChoiceChip(
                    avatar: Icon(c.icon, size: 18),
                    showCheckmark: false,
                    label: Text(c.label),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, DeleteItem()),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
                const Spacer(),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
