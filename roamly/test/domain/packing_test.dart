import 'package:flutter_test/flutter_test.dart';
import 'package:roamly/domain/models/packing_item.dart';
import 'package:roamly/domain/models/record_sync_status.dart';
import 'package:roamly/domain/packing.dart';

PackingItem item(String name, PackingCategory category, {bool packed = false}) {
  final t = DateTime.utc(2026, 12, 1);
  return PackingItem(
    id: name,
    tripId: 'trip-1',
    name: name,
    category: category,
    isPacked: packed,
    version: 1,
    createdAt: t,
    updatedAt: t,
    syncStatus: RecordSyncStatus.synced,
  );
}

void main() {
  group('PackingProgress', () {
    test('counts packed items and gives the fraction', () {
      final progress = PackingProgress.of([
        item('Passport', PackingCategory.documents, packed: true),
        item('Charger', PackingCategory.electronics),
        item('Socks', PackingCategory.clothes, packed: true),
        item('Hat', PackingCategory.clothes),
      ]);
      expect(progress.packed, 2);
      expect(progress.total, 4);
      expect(progress.fraction, 0.5);
      expect(progress.isDone, isFalse);
    });

    test('an empty list is 0% and not "done"', () {
      final progress = PackingProgress.of(const []);
      expect(progress.fraction, 0);
      expect(progress.isDone, isFalse);
    });
  });

  test('groupByCategory keeps the category order and skips empty ones', () {
    final groups = groupByCategory([
      item('Passport', PackingCategory.documents),
      item('Socks', PackingCategory.clothes),
      item('Hat', PackingCategory.clothes),
    ]);
    expect(groups.keys, [PackingCategory.clothes, PackingCategory.documents]);
    expect(groups[PackingCategory.clothes]!.map((i) => i.name), [
      'Socks',
      'Hat',
    ]);
  });
}
