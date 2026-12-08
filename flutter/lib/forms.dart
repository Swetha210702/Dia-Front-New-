import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'workspace.dart';
import 'design.dart';

class Field {
  const Field(
    this.key,
    this.title, {
    this.optional = false,
    this.lines = 1,
    this.options = const [],
    this.min,
    this.max,
    this.whole = false,
    this.time = false,
    this.email = false,
    this.date = false,
    this.month = false,
    this.limit,
    this.optionLabels = const {},
  });
  final String key, title;
  final bool optional, whole, time, email, date, month;
  final int? limit;
  final Map<String, String> optionLabels;
  final int lines;
  final List<String> options;
  final num? min, max;
  String? validate(String value) {
    if (value.trim().isEmpty) return optional ? null : 'Required';
    if (limit != null && value.length > limit!) {
      return 'Use at most $limit characters';
    }
    if (date &&
        (DateTime.tryParse(value)?.toIso8601String().split('T').first !=
                value ||
            !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value))) {
      return 'Use a valid YYYY-MM-DD date';
    }
    if (month && !RegExp(r'^20\d{2}-(0[1-9]|1[0-2])$').hasMatch(value)) {
      return 'Use YYYY-MM, for example 2026-11';
    }
    if (email && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Enter a valid email';
    }
    if (time && !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value)) {
      return 'Use HH:mm';
    }
    if (options.isNotEmpty && !options.contains(value)) {
      return 'Choose a valid option';
    }
    if (min != null) {
      final number = num.tryParse(value);
      if (number == null ||
          !number.isFinite ||
          number < min! ||
          number > max! ||
          (whole && number != number.toInt())) {
        return 'Enter ${whole ? 'a whole number' : 'a number'} from $min to $max';
      }
    }
    return null;
  }

  Object value(String value) =>
      min == null ? value.trim() : num.tryParse(value) ?? value;
}

class Fields extends StatelessWidget {
  const Fields(this.fields, this.values, {super.key, this.choices = false});
  final bool choices;
  final List<Field> fields;
  final Record values;
  @override
  Widget build(BuildContext context) => ResponsiveGrid(
    maxColumns: 2,
    minWidth: 280,
    children: fields.map((field) {
      final value = label(values[field.key]);
      final decoration = InputDecoration(
        labelText: '${field.title}${field.optional ? ' (optional)' : ' *'}',
        hintText: field.time ? 'HH:mm' : null,
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: field.options.isNotEmpty && choices
            ? FormField<String>(
                initialValue: field.options.contains(value) ? value : null,
                validator: (v) => field.validate(v ?? ''),
                builder: (state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(decoration.labelText ?? field.title),
                    const SizedBox(height: 8),
                    for (final option in field.options)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          onPressed: () {
                            values[field.key] = option;
                            state.didChange(option);
                          },
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.all(14),
                            backgroundColor: state.value == option
                                ? Theme.of(context).colorScheme.primary
                                      .withValues(alpha: .08)
                                : null,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                state.value == option
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(option),
                                    if (field.key == 'goal')
                                      Text(
                                        const {
                                              'Fat loss': 'Reduce body fat without significant overall weight change.',
                                              'Weight loss': 'Decrease overall body weight.',
                                              'Muscle gain': 'Build muscle while maintaining a stable weight.',
                                              'Weight gain':
                                                  'Increase body weight.',
                                              'General healthy diet': 'Support overall health and wellness.',
                                            }[option] ??
                                            '',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (state.hasError)
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              )
            : field.options.isNotEmpty
            ? DropdownButtonFormField<String>(
                initialValue: field.options.contains(value) ? value : null,
                isExpanded: true,
                decoration: decoration,
                items: [
                  for (final option in field.options)
                    DropdownMenuItem(
                      value: option,
                      child: Text(
                        field.optionLabels[option] ?? option,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                validator: (value) => field.validate(value ?? ''),
                onChanged: (value) => values[field.key] = value,
              )
            : TextFormField(
                initialValue: value,
                decoration: decoration,
                maxLines: field.lines,
                maxLength: field.limit,
                keyboardType: field.min != null
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : field.email
                    ? TextInputType.emailAddress
                    : TextInputType.text,
                validator: (value) => field.validate(value ?? ''),
                onChanged: (value) => values[field.key] = field.value(value),
              ),
      );
    }).toList(),
  );
}

Future<Record?> editFields(
  BuildContext context,
  String title,
  List<Field> fields,
  Record initial,
) {
  final form = GlobalKey<FormState>();
  final values = {...initial};
  return showDialog<Record>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(key: form, child: Fields(fields, values)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!form.currentState!.validate()) return;
            for (final field in fields) {
              values[field.key] = field.value(label(values[field.key]));
            }
            Navigator.pop(context, values);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

void message(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      behavior: MediaQuery.sizeOf(context).width > 600
          ? SnackBarBehavior.floating
          : SnackBarBehavior.fixed,
      width: MediaQuery.sizeOf(context).width > 600 ? 360 : null,
      showCloseIcon: true,
    ),
  );
}

String saveErrorMessage(Object error) {
  if (error is StateError) return error.message.toString();
  if (error is FirebaseException) {
    return switch (error.code) {
      'permission-denied' => 'Firebase denied this save. Check your workspace access and that the current Firestore rules are published.',
      'unauthenticated' =>
        'Your session has expired. Sign in again before saving.',
      'unavailable' || 'network-request-failed' || 'deadline-exceeded' => 'Firebase could not confirm this save. Check your connection and try again.',
      _ =>
        'Firebase could not save this change (${error.code}). Please try again.',
    };
  }
  return 'Could not save. Check your connection and try again.';
}

Future<bool> persist(
  BuildContext context,
  Future<void> save, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  try {
    await save.timeout(timeout);
    if (context.mounted) message(context, 'Saved to workspace');
    return true;
  } on TimeoutException {
    if (context.mounted) {
      message(
        context,
        'Save confirmation is taking longer than expected. Changes may still sync; check the record before trying again.',
      );
    }
    return false;
  } catch (error) {
    if (context.mounted) {
      message(context, saveErrorMessage(error));
    }
    return false;
  }
}

const goals = [
  'Fat loss',
  'Weight loss',
  'Muscle gain',
  'Weight gain',
  'General healthy diet',
];
const clientFields = [
  Field('name', 'Full name'),
  Field('email', 'Email address', email: true),
  Field('phone', 'Phone', optional: true),
  Field('gymName', 'Gym name', optional: true),
  Field('age', 'Age', min: 1, max: 120, whole: true),
  Field('gender', 'Gender', options: ['Male', 'Female'], optional: true),
  Field('height', 'Height (cm)', min: 30, max: 250),
  Field('weight', 'Weight (kg)', min: 1, max: 400),
  Field('target', 'Target weight (kg)', min: 1, max: 400),
  Field('goal', 'Goal', options: goals),
  Field(
    'diet',
    'Dietary pattern',
    options: ['Vegetarian', 'Vegan', 'Non-vegetarian', 'Eggitarian'],
  ),
  Field(
    'activity',
    'Activity',
    options: [
      'Sedentary',
      'Lightly active',
      'Moderately active',
      'Active',
      'Very active',
    ],
  ),
  Field('status', 'Status', options: ['Active', 'Paused', 'Archived']),
  Field('cuisine', 'Preferred cuisine', optional: true),
  Field('allergies', 'Allergies / exclusions', optional: true),
  Field('conditions', 'Relevant health information', lines: 2, optional: true),
  Field('notes', 'Practitioner notes', lines: 3, optional: true),
];

const intake = [
  (
    'Personal details',
    [
      Field('clientName', 'Client name'),
      Field('gymName', 'Gym name'),
      Field('age', 'Age', min: 1, max: 120, whole: true),
      Field('gender', 'Gender', options: ['Male', 'Female']),
      Field('height', 'Height (cm)', min: 30, max: 250),
      Field('weight', 'Weight (kg)', min: 1, max: 400),
      Field('goal', 'Goal', options: goals),
    ],
  ),
  (
    'Routine and lifestyle',
    [
      Field('wakeTime', 'Wake-up time', time: true),
      Field('sleepTime', 'Sleep time', time: true),
      Field(
        'occupation',
        'Occupation',
        options: ['Student', 'Work from home', 'Work from office'],
      ),
      Field(
        'occupationalSchedule',
        'Occupational schedule with timings',
        lines: 2,
      ),
      Field(
        'lifestyle',
        'Lifestyle',
        options: ['Sedentary', 'Moderate', 'Active', 'Very active'],
      ),
      Field(
        'workoutRoutine',
        'Workout type, timing and duration (or None)',
        lines: 2,
      ),
    ],
  ),
  (
    'Medical history',
    [
      Field(
        'medicalHistory',
        'Past medical conditions and when they began (or None)',
        lines: 2,
      ),
      Field('medications', 'Current medications (or None)', lines: 2),
      Field('procedures', 'Procedures undergone (or None)', lines: 2),
      Field('supplements', 'Supplements consumed (or None)', lines: 2),
      Field(
        'supplementSuggestions',
        'Open to supplement suggestions?',
        options: ['Yes', 'No'],
      ),
    ],
  ),
  (
    'Food habits and preferences',
    [
      Field('breakfastRecall', 'Usual breakfast and time', lines: 2),
      Field('lunchRecall', 'Usual lunch and time', lines: 2),
      Field('dinnerRecall', 'Usual dinner and time', lines: 2),
      Field('snacksRecall', 'Usual snacks and times (or None)', lines: 2),
      Field('allergies', 'Food allergies (or None)', lines: 2),
      Field(
        'dietPreference',
        'Food preference',
        options: ['Veg', 'Non veg', 'Egg (eggitarian)'],
      ),
      Field('likedFoods', 'Foods the client likes', lines: 2, optional: true),
      Field('additionalDetails', 'Anything else', lines: 2, optional: true),
    ],
  ),
];
