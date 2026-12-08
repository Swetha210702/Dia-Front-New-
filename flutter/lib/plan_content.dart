import 'workspace.dart';

String contentText(Object? value) {
  if (value == null) return '';
  if (value is List) {
    return value.map(contentText).where((s) => s.isNotEmpty).join('\n');
  }
  if (value is Map && (value['name'] != null || value['food'] != null)) {
    return [
      value['name'] ?? value['food'],
      value['quantity'] ?? value['portion'] ?? value['serving'],
      value['description'],
    ].where((v) => v != null && v != '').map(contentText).join(' · ');
  }
  if (value is Map) {
    return value.entries
        .where((e) => e.value != null && e.value != '')
        .map((e) => '${e.key}: ${contentText(e.value)}')
        .join('\n');
  }
  return value.toString();
}

Record planContent(Record plan, Record client) {
  final source = record(plan['generatedOutput'] ?? plan['output'] ?? plan);
  final sections = {
    ...record(source['sections']),
    ...record(source['outputSections']),
    ...record(plan['outputSections']),
  };
  final raw = source['meals'] is List
      ? source['meals'] as List
      : plan['meals'] as List? ?? [];
  final days = source['days'] is List
      ? source['days'] as List
      : source['mealPlan'] as List? ?? [];
  final flat = raw.isNotEmpty
      ? raw
      : [
          for (final (i, d) in days.map(record).indexed)
            for (final m in (d['meals'] as List? ?? []).map(record))
              {
                ...m,
                'day': m['day'] ?? d['day'] ?? d['name'] ?? 'Day ${i + 1}',
              },
        ];
  final meals = [
    for (final (i, m) in flat.map(record).indexed)
      {
        'day': contentText(m['day'] ?? m['date']),
        'time': contentText(m['time']),
        'name': contentText(
          m['name'] ?? m['meal'] ?? m['type'] ?? 'Meal ${i + 1}',
        ),
        'food': contentText(m['food'] ?? m['description'] ?? m['items']),
        'portion': contentText(m['portion'] ?? m['serving']),
        'notes': contentText(m['rationale'] ?? m['why'] ?? m['notes']),
        'rationale': contentText(m['rationale'] ?? m['why'] ?? m['notes']),
        'calories': contentText(m['calories'] ?? m['kcal'] ?? '—'),
        'protein': contentText(
          m['protein'] ?? record(m['macros'])['protein'] ?? '—',
        ),
        'carbs': contentText(m['carbs'] ?? record(m['macros'])['carbs'] ?? '—'),
        'fat': contentText(m['fat'] ?? record(m['macros'])['fat'] ?? '—'),
      },
  ];
  const aliases = {
    'summary': ['summary', 'nutritionistNotes'],
    'shopping': ['shopping', 'shoppingList'],
    'preparation': ['mealPreparation', 'preparation'],
    'goals': ['goals', 'personalisedNotes'],
    'lifestyle': ['lifestyle', 'habits'],
    'progress': ['progress', 'followUp'],
    'training': ['training', 'lifestyle'],
    'recovery': ['recovery', 'nutritionistNotes'],
  };
  final text = <String, String>{};
  for (final entry in aliases.entries) {
    Object? value;
    for (final key in entry.value) {
      value = sections[key] ?? source[key];
      if (value != null) break;
    }
    text[entry.key] = contentText(
      value ?? (entry.key == 'summary' ? plan['instructions'] : ''),
    );
  }
  return {
    'client': {...record(source['client']), ...client},
    'sections': sections.map((k, v) => MapEntry(k, contentText(v))),
    'meals': meals,
    'text': text,
    'calories': source['calories'] ?? plan['calories'] ?? '—',
    'start': plan['start'] ?? source['startDate'] ?? plan['created'] ?? '—',
  };
}
