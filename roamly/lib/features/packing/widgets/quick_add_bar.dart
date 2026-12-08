// The "quick add" row at the top of the packing list: type a name, pick a
// category (the icon button) and press Enter or +. The text field keeps the
// focus afterwards, so several items can be added in a row.

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/packing_item.dart';
import '../../../shared/category_styles.dart';

class QuickAddBar extends StatefulWidget {
  const QuickAddBar({super.key, required this.onAdd, this.enabled = true});

  /// Returns true when the item was saved (then the field is cleared).
  final Future<bool> Function(String name, PackingCategory category) onAdd;
  final bool enabled;

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  PackingCategory _category = PackingCategory.clothes;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    // Same rules as the backend's packingSchema: required, max 100.
    if (name.isEmpty) {
      setState(() => _error = 'Type an item first');
      return;
    }
    if (name.length > 100) {
      setState(() => _error = 'Use 100 characters or fewer');
      return;
    }
    setState(() => _error = null);
    final ok = await widget.onAdd(name, _category);
    if (!ok || !mounted) return;
    _name.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category picker: shows the chosen category's icon.
        PopupMenuButton<PackingCategory>(
          tooltip: 'Category: ${_category.label}',
          initialValue: _category,
          onSelected: (c) => setState(() => _category = c),
          itemBuilder: (_) => [
            for (final c in PackingCategory.values)
              PopupMenuItem(
                value: c,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(c.icon),
                  title: Text(c.label),
                ),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.only(top: 4, right: 8),
            child: CircleAvatar(radius: 24, child: Icon(_category.icon)),
          ),
        ),
        Expanded(
          child: TextField(
            controller: _name,
            focusNode: _focus,
            enabled: widget.enabled,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              hintText: 'Add to ${_category.label.toLowerCase()}…',
              errorText: _error,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton.filled(
            tooltip: 'Add item',
            onPressed: widget.enabled ? _submit : null,
            icon: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }
}
