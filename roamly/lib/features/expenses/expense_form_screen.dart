// Expense form: add (/trips/:tripId/expenses/new) or edit / delete
// (/trips/:tripId/expenses/:expenseId).
//
// Validation matches the backend's expenseSchema: amount > 0, a 3-letter
// currency, one of the six categories, a date, an optional stop, note max 300.
// The date can be picked from 30 days before to 30 days after the trip.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/validators.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/stop.dart';
import '../../domain/models/trip.dart';
import '../../shared/category_styles.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/date_field.dart';
import '../../shared/widgets/message_banner.dart';
import '../itinerary/itinerary_providers.dart';
import '../trips/trip_providers.dart';
import 'expense_form_view_model.dart';
import 'expense_providers.dart';

class ExpenseFormScreen extends ConsumerWidget {
  const ExpenseFormScreen({super.key, required this.tripId, this.expenseId});

  final String tripId;
  final String? expenseId; // null = new expense

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider(tripId));
    final expenses = ref.watch(tripExpensesProvider(tripId));
    final stops = ref.watch(tripStopsProvider(tripId));

    return AsyncValueView(
      value: trip,
      data: (trip) => AsyncValueView(
        value: expenses,
        data: (expenses) {
          final existing = expenseId == null
              ? null
              : expenses.where((e) => e.id == expenseId).firstOrNull;
          if (trip == null || (expenseId != null && existing == null)) {
            return Scaffold(
              appBar: AppBar(),
              body: const ErrorView(message: 'This expense no longer exists.'),
            );
          }
          return _ExpenseForm(
            trip: trip,
            existing: existing,
            stops: stops.value ?? const [],
          );
        },
      ),
    );
  }
}

class _ExpenseForm extends ConsumerStatefulWidget {
  const _ExpenseForm({required this.trip, required this.stops, this.existing});

  final Trip trip;
  final List<Stop> stops;
  final Expense? existing;

  @override
  ConsumerState<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<_ExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late String _currency;
  late ExpenseCategory _category;
  late DateTime _paidOn;
  String? _stopId;

  bool get _isEditing => widget.existing != null;

  // Dates allowed: from 30 days before the trip to 30 days after it
  // (e.g. a hotel booked in advance).
  DateTime get _firstDate =>
      widget.trip.startDate.subtract(const Duration(days: 30));
  DateTime get _lastDate => widget.trip.endDate.add(const Duration(days: 30));

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amount = TextEditingController(
      text: e == null
          ? ''
          : (e.amount == e.amount.roundToDouble()
                ? e.amount.toInt().toString()
                : e.amount.toString()),
    );
    _note = TextEditingController(text: e?.note);
    _currency = e?.currency ?? widget.trip.currency;
    _category = e?.category ?? ExpenseCategory.food;
    _stopId = e?.stopId;
    // New expense: today if it is during the trip, otherwise the first day.
    final today = Dates.today();
    final duringTrip =
        !today.isBefore(widget.trip.startDate) &&
        !today.isAfter(widget.trip.endDate);
    _paidOn = e?.paidOn ?? (duringTrip ? today : widget.trip.startDate);
    // A linked stop that was deleted is simply dropped.
    if (_stopId != null && !widget.stops.any((s) => s.id == _stopId)) {
      _stopId = null;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref
        .read(expenseFormViewModelProvider.notifier)
        .save(
          tripId: widget.trip.id,
          existing: widget.existing,
          amount: double.parse(_amount.text.trim()),
          currency: _currency,
          category: _category,
          paidOn: _paidOn,
          stopId: _stopId,
          note: _note.text,
        );
    if (!ok || !mounted) return;
    showSnack(context, _isEditing ? 'Expense updated' : 'Expense added');
    context.pop();
  }

  Future<void> _delete() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this expense?',
      message: 'It will be removed from the trip.',
    );
    if (!confirmed || !mounted) return;
    // Taken before deleting (see stop_form_screen.dart for why).
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(expenseFormViewModelProvider.notifier)
        .delete(widget.existing!.id);
    if (!ok) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Expense deleted'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final saveState = ref.watch(expenseFormViewModelProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit expense' : 'New expense'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete expense',
              icon: const Icon(Icons.delete_outline),
              onPressed: saveState.isSaving ? null : _delete,
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: AppTextField(
                          controller: _amount,
                          label: 'Amount',
                          prefixIcon: Icons.payments_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: Validators.combine([
                            Validators.required('Enter an amount'),
                            Validators.positiveNumber(),
                          ]),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: _currency,
                          decoration: const InputDecoration(
                            labelText: 'Currency',
                          ),
                          items: [
                            // The trip's own currency is always offered.
                            for (final c in {
                              widget.trip.currency,
                              ...AppConfig.currencies,
                            })
                              DropdownMenuItem(value: c, child: Text(c)),
                          ],
                          onChanged: (v) => setState(() => _currency = v!),
                        ),
                      ),
                    ],
                  ),
                  if (_currency != widget.trip.currency)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 12),
                      child: Text(
                        'Not counted in the ${widget.trip.currency} budget.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text('Category', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in ExpenseCategory.values)
                        ChoiceChip(
                          avatar: Icon(c.icon, size: 18, color: c.color),
                          // The icon already shows the choice; a tick would cover it.
                          showCheckmark: false,
                          label: Text(c.label),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DateField(
                    label: 'Date',
                    initialValue: _paidOn,
                    firstDate: _firstDate,
                    lastDate: _lastDate,
                    validator: (v) => v == null ? 'Pick a date' : null,
                    onChanged: (d) => _paidOn = d,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    initialValue: _stopId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Linked stop (optional)',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('None')),
                      for (final s in widget.stops)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text(
                            'Day ${s.dayNo} · ${s.title}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _stopId = v),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _note,
                    label: 'Note (optional)',
                    hint: 'e.g. Tuk-tuk to the station',
                    prefixIcon: Icons.notes,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 300,
                    validator: Validators.maxLength(300),
                  ),
                  if (saveState.errorMessage != null) ...[
                    const SizedBox(height: 16),
                    MessageBanner(message: saveState.errorMessage!),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: saveState.isSaving ? null : _save,
                      icon: const Icon(Icons.check),
                      label: Text(_isEditing ? 'Save changes' : 'Add expense'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
