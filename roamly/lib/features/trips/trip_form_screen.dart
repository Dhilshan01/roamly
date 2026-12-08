// Trip form: create a trip (/trips/new) or edit one (/trips/:tripId/edit).
//
// Validation matches the backend's tripSchema: title and destination are
// required (max 100 characters), end date >= start date, budget >= 0, and a
// 3-letter currency.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/validators.dart';
import '../../domain/models/trip.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/date_field.dart';
import '../../shared/widgets/message_banner.dart';
import 'trip_form_view_model.dart';
import 'trip_providers.dart';

class TripFormScreen extends ConsumerWidget {
  const TripFormScreen({super.key, this.tripId});

  /// null = create a new trip.
  final String? tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = tripId;
    if (id == null) return const _TripForm(existing: null);

    // Editing: wait for the trip to load from the local database.
    return AsyncValueView(
      value: ref.watch(tripProvider(id)),
      data: (trip) => trip == null
          ? Scaffold(
              appBar: AppBar(),
              body: const ErrorView(message: 'This trip no longer exists.'),
            )
          : _TripForm(existing: trip),
    );
  }
}

class _TripForm extends ConsumerStatefulWidget {
  const _TripForm({required this.existing});

  final Trip? existing;

  @override
  ConsumerState<_TripForm> createState() => _TripFormState();
}

class _TripFormState extends ConsumerState<_TripForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _destination;
  late final TextEditingController _budget;
  DateTime? _start;
  DateTime? _end;
  late String _currency;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final trip = widget.existing;
    _title = TextEditingController(text: trip?.title);
    _destination = TextEditingController(text: trip?.destination);
    _budget = TextEditingController(
      text: trip == null ? '' : _formatNumber(trip.budget),
    );
    _start = trip?.startDate;
    _end = trip?.endDate;
    _currency = trip?.currency ?? AppConfig.defaultCurrency;
  }

  /// 1500.0 -> "1500", 1500.5 -> "1500.5"
  static String _formatNumber(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toString();

  @override
  void dispose() {
    _title.dispose();
    _destination.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final id = await ref
        .read(tripFormViewModelProvider.notifier)
        .save(
          existing: widget.existing,
          title: _title.text,
          destination: _destination.text,
          startDate: _start!,
          endDate: _end!,
          budget: double.parse(_budget.text.trim()),
          currency: _currency,
        );
    if (id == null || !mounted) return;

    showSnack(context, _isEditing ? 'Trip updated' : 'Trip created');
    if (_isEditing) {
      context.pop();
    } else {
      context.go('/trips/$id'); // open the new trip
    }
  }

  @override
  Widget build(BuildContext context) {
    final saveState = ref.watch(tripFormViewModelProvider);
    final today = Dates.today();
    // Dates can be picked from 5 years back to 5 years ahead.
    final firstDate = DateTime(today.year - 5);
    final lastDate = DateTime(today.year + 5, 12, 31);

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit trip' : 'New trip')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppTextField(
                    controller: _title,
                    label: 'Title',
                    hint: 'e.g. Christmas in Kandy',
                    prefixIcon: Icons.title,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    validator: Validators.combine([
                      Validators.required('Title is required'),
                      Validators.maxLength(100),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _destination,
                    label: 'Destination',
                    hint: 'e.g. Kandy, Sri Lanka',
                    prefixIcon: Icons.place_outlined,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.combine([
                      Validators.required('Destination is required'),
                      Validators.maxLength(100),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  // Start and end date side by side on wide screens,
                  // stacked on small phones.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final startField = DateField(
                        label: 'Start date',
                        initialValue: _start,
                        firstDate: firstDate,
                        lastDate: lastDate,
                        validator: (v) => v == null ? 'Pick a date' : null,
                        onChanged: (d) {
                          setState(() => _start = d);
                          // Re-check the end date against the new start date.
                          _formKey.currentState?.validate();
                        },
                      );
                      final endField = DateField(
                        label: 'End date',
                        icon: Icons.event_outlined,
                        initialValue: _end,
                        firstDate: firstDate,
                        lastDate: lastDate,
                        validator: (v) => Validators.dateNotBefore(v, _start),
                        onChanged: (d) => setState(() => _end = d),
                      );
                      if (constraints.maxWidth < 400) {
                        return Column(
                          children: [
                            startField,
                            const SizedBox(height: 16),
                            endField,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: startField),
                          const SizedBox(width: 12),
                          Expanded(child: endField),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: AppTextField(
                          controller: _budget,
                          label: 'Budget',
                          hint: '0 if none',
                          prefixIcon: Icons.account_balance_wallet_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: Validators.combine([
                            Validators.required('Enter a budget (0 if none)'),
                            Validators.nonNegativeNumber(),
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
                            for (final c in AppConfig.currencies)
                              DropdownMenuItem(value: c, child: Text(c)),
                          ],
                          onChanged: (v) => setState(() => _currency = v!),
                        ),
                      ),
                    ],
                  ),
                  if (saveState.errorMessage != null) ...[
                    const SizedBox(height: 16),
                    MessageBanner(message: saveState.errorMessage!),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: saveState.isSaving ? null : _save,
                      icon: saveState.isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check),
                      label: Text(_isEditing ? 'Save changes' : 'Create trip'),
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
