// Packing-list rules in plain Dart (no Flutter), so they are easy to test.

import 'models/packing_item.dart';

/// How much of a list is packed.
class PackingProgress {
  const PackingProgress({required this.packed, required this.total});

  factory PackingProgress.of(Iterable<PackingItem> items) => PackingProgress(
    packed: items.where((i) => i.isPacked).length,
    total: items.length,
  );

  final int packed;
  final int total;

  /// 0.0 – 1.0 (0 for an empty list).
  double get fraction => total == 0 ? 0 : packed / total;

  bool get isDone => total > 0 && packed == total;
}

/// Groups items by category, in the order the categories are declared
/// (clothes, toiletries, …). Empty categories are left out.
Map<PackingCategory, List<PackingItem>> groupByCategory(
  List<PackingItem> items,
) => {
  for (final category in PackingCategory.values)
    if (items.any((i) => i.category == category))
      category: items.where((i) => i.category == category).toList(),
};
