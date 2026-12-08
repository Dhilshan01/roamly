// DateField / TimeField
// ---------------------
// Form fields that open the Material date / time picker when tapped and show
// the chosen value. They are FormFields, so they take part in Form
// validation exactly like a TextFormField (errors appear under the field).

import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';

class DateField extends FormField<DateTime> {
  DateField({
    super.key,
    required String label,
    super.initialValue,
    required DateTime firstDate,
    required DateTime lastDate,
    super.validator,
    ValueChanged<DateTime>? onChanged,
    IconData icon = Icons.calendar_today_outlined,
  }) : super(
         autovalidateMode: AutovalidateMode.onUserInteraction,
         builder: (state) {
           Future<void> pick() async {
             // Close the keyboard of the field that was being edited.
             FocusScope.of(state.context).unfocus();
             final picked = await showDatePicker(
               context: state.context,
               initialDate: state.value ?? DateTime.now(),
               firstDate: firstDate,
               lastDate: lastDate,
             );
             if (picked == null) return;
             state.didChange(picked);
             onChanged?.call(picked);
           }

           return InkWell(
             onTap: pick,
             borderRadius: BorderRadius.circular(12),
             child: InputDecorator(
               decoration: InputDecoration(
                 labelText: label,
                 prefixIcon: Icon(icon),
                 errorText: state.errorText,
               ),
               child: Text(
                 state.value == null ? 'Select' : Formatters.date(state.value!),
               ),
             ),
           );
         },
       );
}

/// Picks a time; the value is "HH:mm" text (or null = no time).
class TimeField extends FormField<String> {
  TimeField({
    super.key,
    required String label,
    super.initialValue,
    ValueChanged<String?>? onChanged,
  }) : super(
         builder: (state) {
           Future<void> pick() async {
             FocusScope.of(state.context).unfocus();
             final current = state.value;
             final picked = await showTimePicker(
               context: state.context,
               initialTime: current == null
                   ? const TimeOfDay(hour: 9, minute: 0)
                   : TimeOfDay(
                       hour: int.parse(current.substring(0, 2)),
                       minute: int.parse(current.substring(3, 5)),
                     ),
             );
             if (picked == null) return;
             final value = Formatters.hhmm(picked.hour, picked.minute);
             state.didChange(value);
             onChanged?.call(value);
           }

           return InkWell(
             onTap: pick,
             borderRadius: BorderRadius.circular(12),
             child: InputDecorator(
               decoration: InputDecoration(
                 labelText: label,
                 prefixIcon: const Icon(Icons.schedule),
                 suffixIcon: state.value == null
                     ? null
                     : IconButton(
                         tooltip: 'Clear time',
                         icon: const Icon(Icons.clear),
                         onPressed: () {
                           state.didChange(null);
                           onChanged?.call(null);
                         },
                       ),
               ),
               child: Text(state.value ?? 'No time'),
             ),
           );
         },
       );
}
