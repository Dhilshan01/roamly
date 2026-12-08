// Journal form: write an entry (/trips/:tripId/journal/new) or edit / delete
// one (/trips/:tripId/journal/:entryId).
//
// Validation matches the backend's journalSchema: text required (max 5000),
// mood optional (one of the five moods), stop optional. No photo: photo_url
// is always null in this app.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/validators.dart';
import '../../domain/models/journal_entry.dart';
import '../../domain/models/stop.dart';
import '../../domain/models/trip.dart';
import '../../shared/category_styles.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/message_banner.dart';
import '../itinerary/itinerary_providers.dart';
import '../trips/trip_providers.dart';
import 'journal_form_view_model.dart';
import 'journal_providers.dart';

class JournalFormScreen extends ConsumerWidget {
  const JournalFormScreen({super.key, required this.tripId, this.entryId});

  final String tripId;
  final String? entryId; // null = new entry

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider(tripId));
    final entries = ref.watch(tripJournalProvider(tripId));
    final stops = ref.watch(tripStopsProvider(tripId));

    return AsyncValueView(
      value: trip,
      data: (trip) => AsyncValueView(
        value: entries,
        data: (entries) {
          final existing = entryId == null
              ? null
              : entries.where((e) => e.id == entryId).firstOrNull;
          if (trip == null || (entryId != null && existing == null)) {
            return Scaffold(
              appBar: AppBar(),
              body: const ErrorView(message: 'This entry no longer exists.'),
            );
          }
          return _JournalForm(
            trip: trip,
            existing: existing,
            stops: stops.value ?? const [],
          );
        },
      ),
    );
  }
}

class _JournalForm extends ConsumerStatefulWidget {
  const _JournalForm({required this.trip, required this.stops, this.existing});

  final Trip trip;
  final List<Stop> stops;
  final JournalEntry? existing;

  @override
  ConsumerState<_JournalForm> createState() => _JournalFormState();
}

class _JournalFormState extends ConsumerState<_JournalForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _body;
  Mood? _mood;
  String? _stopId;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _body = TextEditingController(text: e?.body);
    _mood = e?.mood;
    _stopId = e?.stopId;
    // A linked stop that was deleted is simply dropped.
    if (_stopId != null && !widget.stops.any((s) => s.id == _stopId)) {
      _stopId = null;
    }
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref
        .read(journalFormViewModelProvider.notifier)
        .save(
          tripId: widget.trip.id,
          existing: widget.existing,
          body: _body.text,
          mood: _mood,
          stopId: _stopId,
        );
    if (!ok || !mounted) return;
    showSnack(context, _isEditing ? 'Entry updated' : 'Entry saved');
    context.pop();
  }

  Future<void> _delete() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message: 'This journal entry will be removed.',
    );
    if (!confirmed || !mounted) return;
    // Taken before deleting (see stop_form_screen.dart for why).
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(journalFormViewModelProvider.notifier)
        .delete(widget.existing!.id);
    if (!ok) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Entry deleted'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final saveState = ref.watch(journalFormViewModelProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit entry' : 'New entry'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete entry',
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
                  Text('How was it?', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in Mood.values)
                        ChoiceChip(
                          label: Text('${m.emoji} ${m.label}'),
                          selected: _mood == m,
                          selectedColor: m.color.withValues(alpha: 0.3),
                          // Tapping the selected mood again clears it.
                          onSelected: (on) =>
                              setState(() => _mood = on ? m : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _body,
                    label: 'What happened?',
                    hint: 'Write about your day…',
                    maxLines: 10,
                    minLines: 5,
                    maxLength: 5000,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.combine([
                      Validators.required('Write something first'),
                      Validators.maxLength(5000),
                    ]),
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
                      label: Text(_isEditing ? 'Save changes' : 'Save entry'),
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
