// The icon and colour of every category, in ONE place, so an expense
// category or a packing category looks the same on every screen.
// (The categories themselves are defined in domain/models; this file only
// adds the Flutter look, which the domain layer must not know about.)

import 'package:material_ui/material_ui.dart';

import '../domain/models/expense.dart';
import '../domain/models/journal_entry.dart';
import '../domain/models/packing_item.dart';

extension ExpenseCategoryStyle on ExpenseCategory {
  IconData get icon => switch (this) {
    ExpenseCategory.food => Icons.restaurant,
    ExpenseCategory.transport => Icons.directions_bus,
    ExpenseCategory.accommodation => Icons.hotel,
    ExpenseCategory.activities => Icons.local_activity,
    ExpenseCategory.shopping => Icons.shopping_bag,
    ExpenseCategory.other => Icons.receipt_long,
  };

  Color get color => switch (this) {
    ExpenseCategory.food => const Color(0xFFE76F51),
    ExpenseCategory.transport => const Color(0xFF2A9D8F),
    ExpenseCategory.accommodation => const Color(0xFF5E60CE),
    ExpenseCategory.activities => const Color(0xFFF4A261),
    ExpenseCategory.shopping => const Color(0xFFD62C8A),
    ExpenseCategory.other => const Color(0xFF6C757D),
  };
}

extension PackingCategoryStyle on PackingCategory {
  IconData get icon => switch (this) {
    PackingCategory.clothes => Icons.checkroom,
    PackingCategory.toiletries => Icons.soap,
    PackingCategory.electronics => Icons.cable,
    PackingCategory.documents => Icons.badge_outlined,
    PackingCategory.health => Icons.medical_services_outlined,
    PackingCategory.other => Icons.category_outlined,
  };
}

extension MoodStyle on Mood {
  Color get color => switch (this) {
    Mood.amazing => const Color(0xFF2A9D8F),
    Mood.good => const Color(0xFF52B788),
    Mood.okay => const Color(0xFFE9C46A),
    Mood.tired => const Color(0xFF8D99AE),
    Mood.bad => const Color(0xFFE76F51),
  };
}

/// A round coloured icon for a category (used in list rows).
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.icon,
    required this.color,
    this.radius = 20,
  });

  final IconData icon;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: color.withValues(alpha: 0.15),
    child: Icon(icon, color: color, size: radius),
  );
}
