import 'dart:convert';

import 'workspace.dart';
import 'plan_template.dart';
import 'plan_content.dart';

final List<Record> documentTemplates = (jsonDecode(r'''[
  {
    "id": "dietograms-booklet-v1",
    "name": "Signature booklet",
    "description": "The supplied 21-page booklet, with green accents and image boxes.",
    "accent": "#679900",
    "kind": "booklet",
    "pages": 21
  },
  {
    "id": "clinical-v1",
    "name": "Clinical clarity",
    "description": "A restrained clinical report with client summary, meal schedule and review notes.",
    "accent": "#284b63",
    "kind": "clinical",
    "pages": 3
  },
  {
    "id": "weekly-v1",
    "name": "Weekly planner",
    "description": "A weekly overview, daily meal schedule and practical preparation checklist.",
    "accent": "#33776d",
    "kind": "weekly",
    "pages": 3
  },
  {
    "id": "wellness-v1",
    "name": "Wellness journal",
    "description": "A welcoming illustrated plan with goals, nutrition notes and progress prompts.",
    "accent": "#9a5d42",
    "kind": "wellness",
    "pages": 4
  },
  {
    "id": "performance-v1",
    "name": "Performance plan",
    "description": "A concise schedule with training context, fuelling notes and follow-up.",
    "accent": "#65538b",
    "kind": "performance",
    "pages": 3
  },
  {
    "id": "custom-v1",
    "name": "Blank custom document",
    "description": "Start with a blank page and add your own headings, text, tables and images.",
    "accent": "#52636a",
    "kind": "custom",
    "pages": 1
  }
]
''') as List).map(record).toList();
Record templateById(String id) => documentTemplates.firstWhere(
  (t) => t['id'] == id,
  orElse: () => throw StateError('Choose a valid document template.'),
);
Record applySelectedTemplate(
  Record plan,
  Record client, {
  String templateId = 'dietograms-booklet-v1',
}) {
  final t = templateById(templateId),
      accent = label(t['accent']),
      c = planContent(plan, client),
      person = record(c['client']),
      text = record(c['text']);
  final meals = (c['meals'] as List).map(record).toList();
  String e(Object? v) => te(contentText(v));
  if (t['kind'] == 'booklet') {
    final p = applyPlanTemplate(
      {...plan, 'meals': meals},
      person,
      sections: record(c['sections']),
    );
    p['meals'] = plan['meals'] ?? [];
    p['style'] = {
      ...record(p['style']),
      'templateId': templateId,
      'freeLayout': false,
    };
    return p;
  }
  String title(String s) => '<h1 style="color:$accent">${e(s)}</h1>';
  String para(Object? v) {
    final lines = contentText(v).split('\n').where((s) => s.isNotEmpty);
    return lines.isEmpty
        ? '<p>Add practitioner notes.</p>'
        : lines.map((s) => '<p>${e(s)}</p>').join();
  }

  String table(List<String> heads, List<List<Object?>> rows) =>
      '<table class="custom-table"><thead><tr>${heads.map((v) => '<th style="background-color:$accent;color:#ffffff">${e(v)}</th>').join()}</tr></thead><tbody>${rows.map((row) => '<tr>${row.map((v) => '<td>${e(v)}</td>').join()}</tr>').join()}</tbody></table>';
  String check(Object? v) {
    final lines = contentText(v)
        .split('\n')
        .where((s) => s.isNotEmpty)
        .toList();
    return '<ul>${(lines.isEmpty ? ['Add an item'] : lines).map((s) => '<li>☐ ${e(s)}</li>').join()}</ul>';
  }

  final profile = table(
    ['Client', 'Goal', 'Start / review'],
    [
      [person['name'] ?? '—', person['goal'] ?? '—', c['start']],
    ],
  );
  final mealTable = table(
    ['Time / day', 'Meal & portions', 'Practitioner notes', 'kcal'],
    [
      for (final m in meals.isEmpty ? [<String, dynamic>{}] : meals)
        [
          [m['day'], m['time']].where((v) => v != null && v != '').join(' · '),
          [
            m['name'],
            m['food'],
            m['portion'],
          ].where((v) => v != null && v != '').join('\n'),
          m['notes'],
          m['calories'],
        ],
    ],
  );
  const signoff =
      '<h2>Practitioner sign-off</h2><p>Prepared by: ____________________</p><p>Review date: ____________________</p>';
  final grouped = meals
      .map((m) => label(m['day']))
      .where((d) => d.isNotEmpty)
      .toSet()
      .toList();
  final week = <List<Object?>>[];
  for (var i = 0; i < 7; i++) {
    final day = i < grouped.length
        ? grouped[i]
        : [
            'Monday',
            'Tuesday',
            'Wednesday',
            'Thursday',
            'Friday',
            'Saturday',
            'Sunday',
          ][i];
    week.add([
      day,
      for (final type in ['breakfast', 'lunch', 'dinner', 'snack'])
        ((meals
                    .where(
                      (m) =>
                          m['day'] == day &&
                          label(m['name']).toLowerCase().contains(type),
                    )
                    .map(
                      (m) => [
                        m['food'],
                        m['portion'],
                      ].where((v) => v != null && v != '').join(' · '),
                    )
                    .join('\n'))
                .isEmpty
            ? 'Add meal'
            : meals
                  .where(
                    (m) =>
                        m['day'] == day &&
                        label(m['name']).toLowerCase().contains(type),
                  )
                  .map(
                    (m) => [
                      m['food'],
                      m['portion'],
                    ].where((v) => v != null && v != '').join(' · '),
                  )
                  .join('\n')),
    ]);
  }
  final List<String> pages = switch (t['kind']) {
    'custom' => ['<p><br></p>'],
    'clinical' => [
      '<p style="color:$accent">CLINICAL NUTRITION · CLIENT REPORT</p>${title('Nutrition assessment & prescription')}$profile<h2>Clinical context</h2>${table(['Age', 'Height', 'Weight', 'Dietary restrictions'], [
        [person['age'] ?? '—', person['height'] ?? '—', person['weight'] ?? '—', person['allergies'] ?? person['restrictions'] ?? 'Not recorded'],
      ])}<h2>Practitioner summary</h2>${para(text['summary'])}<h2>Goals agreed with the client</h2>${para(text['goals'])}',
      '${title('Prescribed meal schedule')}$mealTable',
      '${title('Care plan & review')}${table(['Follow-up', 'Outcome / action'], [
        ['Next appointment', 'Add review date'],
        ['Progress markers', label(text['progress']).isEmpty ? 'Add agreed markers' : text['progress']],
      ])}<h2>Nutrition notes</h2>${para(text['lifestyle'])}$signoff${imageSlot('clinical-review')}',
    ],
    'weekly' => [
      '<p>WEEK AT A GLANCE</p>${title('Your seven-day meal planner')}$profile${table(['Day', 'Breakfast', 'Lunch', 'Dinner', 'Snacks'], week)}',
      '${title('Meals & portion guide')}$mealTable',
      '${title('Shop once. Prepare ahead.')}${check(text['shopping'])}<h2>Preparation checklist</h2>${check(text['preparation'])}<h2>Weekly review</h2>${para(text['progress'])}${imageSlot('weekly-preparation')}',
    ],
    'wellness' => [
      '<p style="letter-spacing:3px;color:$accent">YOUR WELLNESS JOURNAL</p>${title(person['name'] != null ? '${person['name']}’s nutrition journey' : 'Your nutrition journey')}${imageSlot('wellness-cover')}<blockquote>${e(label(text['goals']).isEmpty ? 'Add your client’s intention for this plan.' : text['goals'])}</blockquote>',
      '${title('Meals for your everyday rhythm')}${(meals.isEmpty ? [<String, dynamic>{}] : meals).map((m) => '<h2>${e([m['time'], m['name']].where((v) => v != null && v != '').join(' · '))}</h2>${para(m['food'])}<p><strong>Portion:</strong> ${e(m['portion'] ?? '—')} · ${e(m['calories'] ?? '—')} kcal</p>${para(m['notes'])}<hr>').join()}',
      '${title('Small habits, steady progress')}${check(text['lifestyle'])}${table(['Habit', 'M', 'T', 'W', 'T', 'F', 'S', 'S'], [
        ['Add a habit', '', '', '', '', '', '', ''],
        ['Add a habit', '', '', '', '', '', '', ''],
        ['Add a habit', '', '', '', '', '', '', ''],
      ])}<h2>Your preparation ritual</h2>${para(text['preparation'])}',
      '${title('Reflect & reset')}$profile<h2>What went well?</h2><p>Add reflections.</p><h2>What will you change?</h2><p>Add next steps.</p>${para(text['progress'])}${imageSlot('wellness-progress')}$signoff',
    ],
    _ => [
      '<p style="background-color:$accent;color:#ffffff;padding:18px">PERFORMANCE NUTRITION · FUELLING STRATEGY</p>${title('Fuel. Train. Recover.')}$profile${table(['Daily energy', 'Plan focus'], [
        ['${c['calories']} kcal', person['goal'] ?? 'Add performance objective'],
      ])}<h2>Training context</h2>${para(text['training'])}${imageSlot('performance-cover')}<h2>Session priorities</h2>${para(text['goals'])}',
      '${title('Fuelling timeline')}${table(['Time / session', 'Meal & portion', 'Energy', 'Protein', 'Carbs', 'Fat'], [
        for (final m in meals.isEmpty ? [<String, dynamic>{}] : meals) [
            [m['day'], m['time']].where((v) => v != null && v != '').join(' · '),
            [m['name'], m['food'], m['portion']].where((v) => v != null && v != '').join('\n'),
            m['calories'],
            m['protein'],
            m['carbs'],
            m['fat'],
          ],
      ])}<h2>Session notes</h2>${para(text['summary'])}',
      '${title('Recovery & next session')}${para(text['recovery'])}${table(['Review marker', 'Observation'], [
        ['Training response', 'Add practitioner notes'],
        ['Recovery', 'Add practitioner notes'],
        ['Next check-in', 'Add review date'],
      ])}<h2>Preparation</h2>${check(text['preparation'])}$signoff',
    ],
  };
  final docs = [
    for (final (i, p) in pages.indexed)
      '<div class="library-page" data-library-page="$templateId-$i">$p</div>',
  ];
  return {
    ...plan,
    'documentPages': docs,
    'documentHtml': docs.join('<div class="document-page-break"><br></div>'),
    'documentManualBreaks': List.generate(docs.length, (i) => i > 0),
    'style': {
      ...record(plan['style']),
      'templateId': templateId,
      'font': 'Lato',
      'size': 12,
      'headingSize': 25,
      'colour': accent,
      'textColour': '#303039',
      'pageSize': 'A4',
      'orientation': t['kind'] == 'weekly' ? 'Landscape' : 'Portrait',
      'margin': 15,
      'logoHeight': 35,
      'logoAlign': 'right',
      'freeLayout': true,
    },
  };
}
