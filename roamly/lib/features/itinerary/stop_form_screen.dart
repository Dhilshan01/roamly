// Stop form: add a stop (/trips/:tripId/stops/new?day=2) or edit / delete
// one (/trips/:tripId/stops/:stopId).
//
// Validation matches the backend's stopSchema: day >= 1 (here limited to the
// trip's days), title required (max 100), location max 200, time "HH:mm"
// (guaranteed by the time picker), notes max 1000.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../domain/itinerary.dart';
import '../../domain/models/stop.dart';
import '../../domain/models/trip.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/date_field.dart';
import '../../shared/widgets/message_banner.dart';
import '../trips/trip_providers.dart';
import 'itinerary_providers.dart';
import 'stop_form_view_model.dart';

class StopFormScreen extends ConsumerWidget {
  const StopFormScreen({
    super.key,
    required this.tripId,
    this.stopId,
    this.initialDay,
  });

  final String tripId;
  final String? stopId; // null = new stop
  final int? initialDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider(tripId));
    final stops = ref.watch(tripStopsProvider(tripId));

    return AsyncValueView(
      value: trip,
      data: (trip) => AsyncValueView(
        value: stops,
        data: (stops) {
          final existing = stopId == null
              ? null
              : stops.where((s) => s.id == stopId).firstOrNull;
          if (trip == null || (stopId != null && existing == null)) {
            return Scaffold(
              appBar: AppBar(),
              body: const ErrorView(message: 'This stop no longer exists.'),
            );
          }
          return _StopForm(
            trip: trip,
            existing: existing,
            initialDay: initialDay,
          );
        },
      ),
    );
  }
}

class _StopForm extends ConsumerStatefulWidget {
  const _StopForm({required this.trip, this.existing, this.initialDay});

  final Trip trip;
  final Stop? existing;
  final int? initialDay;

  @override
  ConsumerState<_StopForm> createState() => _StopFormState();
}

class _StopFormState extends ConsumerState<_StopForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  late int _dayNo;
  String? _time;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final stop = widget.existing;
    _title = TextEditingController(text: stop?.title);
    _location = TextEditingController(text: stop?.location);
    _notes = TextEditingController(text: stop?.notes);
    _time = stop?.startTime;
    final requestedDay = stop?.dayNo ?? widget.initialDay ?? 1;
    _dayNo = requestedDay.clamp(1, _dayCount);
  }

  /// The days to choose from: the trip's days, plus the stop's current day if
  /// the trip was shortened after the stop was added.
  int get _dayCount {
    final stopDay = widget.existing?.dayNo ?? 1;
    return stopDay > widget.trip.durationDays
        ? stopDay
        : widget.trip.durationDays;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref
        .read(stopFormViewModelProvider.notifier)
        .save(
          tripId: widget.trip.id,
          existing: widget.existing,
          dayNo: _dayNo,
          title: _title.text,
          location: _location.text,
          startTime: _time,
          notes: _notes.text,
        );
    if (!ok || !mounted) return;
    showSnack(context, _isEditing ? 'Stop updated' : 'Stop added');
    context.pop();
  }

  Future<void> _delete() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this stop?',
      message:
          '"${widget.existing!.title}" will be removed from the itinerary.',
    );
    if (!confirmed || !mounted) return;
    // Taken BEFORE deleting: as soon as the stop is gone, the database stream
    // updates and this form is replaced, so `context` can't be used after.
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(stopFormViewModelProvider.notifier)
        .delete(widget.existing!.id);
    if (!ok) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Stop deleted'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final saveState = ref.watch(stopFormViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit stop' : 'New stop'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete stop',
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
                  DropdownButtonFormField<int>(
                    initialValue: _dayNo,
                    decoration: const InputDecoration(
                      labelText: 'Day',
                      prefixIcon: Icon(Icons.today_outlined),
                    ),
                    items: [
                      for (var d = 1; d <= _dayCount; d++)
                        DropdownMenuItem(
                          value: d,
                          child: Text(
                            'Day $d · '
                            '${Formatters.dayLabel(dateOfDay(widget.trip, d))}',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _dayNo = v!),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _title,
                    label: 'Title',
                    hint: 'e.g. Temple of the Tooth',
                    prefixIcon: Icons.flag_outlined,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    validator: Validators.combine([
                      Validators.required('Title is required'),
                      Validators.maxLength(100),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _location,
                    label: 'Location (optional)',
                    prefixIcon: Icons.place_outlined,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.maxLength(200),
                  ),
                  const SizedBox(height: 16),
                  TimeField(
                    label: 'Time (optional)',
                    initialValue: _time,
                    onChanged: (v) => _time = v,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _notes,
                    label: 'Notes (optional)',
                    prefixIcon: Icons.notes,
                    maxLines: 4,
                    minLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.maxLength(1000),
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
                      icon: const Icon(Icons.check),
                      label: Text(_isEditing ? 'Save changes' : 'Add stop'),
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
