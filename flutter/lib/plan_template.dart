import 'dart:convert';

import 'workspace.dart';

final Record bookletTemplate = record(
  jsonDecode(
    r'''{"id":"dietograms-booklet-v1","version":1,"pageSize":"A4","accent":"#679900","highlight":"#afe04d","referencePages":21,"mealColumns":["Time","Meals","Know why you eat","Cals"],"pages":[{"id":"cover","title":"Here\u2019s your Customised Diet Plan","kind":"cover","imageSlots":["cover-hero"]},{"id":"welcome","title":"Here is a quick preview of how to use the diet plan","kind":"welcome","imageSlots":["welcome-food"]},{"id":"contents","title":"Overview of Contents","kind":"contents","imageSlots":["contents-food"]},{"id":"client","title":"Client details","kind":"client","imageSlots":["client-fitness"]},{"id":"meals-1","title":"Customised Diet Plan","kind":"meals","imageSlots":[]},{"id":"meals-2","title":"Customised Diet Plan","kind":"meals","imageSlots":[]},{"id":"meals-3","title":"Customised Diet Plan","kind":"meals","imageSlots":[]},{"id":"meals-4","title":"Customised Diet Plan","kind":"meals","imageSlots":[]},{"id":"meals-5","title":"Customised Diet Plan","kind":"meals","imageSlots":[]},{"id":"notes-1","title":"Important notes from our nutritionist","kind":"nutritionistNotes","imageSlots":["nutritionist-1"]},{"id":"notes-2","title":"Important notes from our nutritionist","kind":"personalisedNotes","imageSlots":["nutritionist-2"]},{"id":"nutrition","title":"Nutritional guidelines","kind":"nutritionalGuidelines","imageSlots":["nutrition-protein","nutrition-carbs","nutrition-fats"]},{"id":"preparation","title":"Meal Preparation Tips","kind":"mealPreparation","imageSlots":["preparation-1","preparation-2","preparation-3"]},{"id":"shopping","title":"Shopping List and Tips","kind":"shopping","imageSlots":["shopping-1","shopping-2","shopping-3"]},{"id":"budget","title":"Budget Shopping Advice","kind":"budget","imageSlots":["budget-shopping"]},{"id":"lifestyle","title":"Behavioral And Lifestyle Tips","kind":"lifestyle","imageSlots":["exercise-diagram"]},{"id":"goals","title":"Tips for Mindful Eating and Building Healthy Habits","kind":"goals","imageSlots":["goals-food","goals-activity","goals-progress"]},{"id":"progress","title":"Tips for Measuring Progress and Celebrating Milestones","kind":"progress","imageSlots":["progress-measurements","progress-wellbeing","progress-milestones"]},{"id":"disclaimer","title":"Disclaimer","kind":"disclaimer","imageSlots":["disclaimer-image"]},{"id":"closing","title":"Happy Dieting","kind":"closing","imageSlots":["feedback-image"]},{"id":"thanks","title":"Thank You","kind":"thanks","imageSlots":[]}]}''',
  ),
);
String te(Object? v) => const HtmlEscape().convert(label(v));
String imageSlot(String id) =>
    '<div class="template-image-slot" data-image-slot="$id" style="min-height:${id == 'cover-hero' ? 380 : 150}px;border:1px dashed #8bad58;padding:12px;background-color:#f7faef"><p>Image</p></div>';
Record applyPlanTemplate(
  Record plan,
  Record client, {
  Record sections = const {},
}) {
  final pages = <String>[];
  final meals = (plan['meals'] as List? ?? []).map(record).toList();
  final perPage = (meals.length / 5).ceil().clamp(1, 100);
  var mealPage = 0;
  for (final item in bookletTemplate['pages'] as List) {
    final p = record(item);
    final slots = List<String>.from(p['imageSlots'] as List);
    String body = '';
    switch (p['kind']) {
      case 'cover':
        body =
            '<p>DIETOGRAMS</p><h1>${te(p['title'])}</h1><p>${te(client['name'] ?? 'Client name')}</p>${imageSlot(slots.first)}';
      case 'contents':
        body =
            '<h1>${te(p['title'])}</h1><ol>${(bookletTemplate['pages'] as List).skip(11).take(7).map((e) => '<li>${te(e['title'])}</li>').join()}</ol>${imageSlot(slots.first)}';
      case 'client':
        body =
            '${imageSlot(slots.first)}<h1>Client details</h1><table><tbody>${[('Client name', client['name']), ('Age', client['age']), ('Gender', client['gender']), ('Height (cm)', client['height']), ('Weight (kg)', client['weight'])].map((e) => '<tr><th>${te(e.$1)}</th><td style="background-color:#afe04d">${te(e.$2 ?? '—')}</td></tr>').join()}</tbody></table><p>Here’s your customised diet plan.</p>';
      case 'meals':
        final rows = meals.skip(mealPage++ * perPage).take(perPage).toList();
        body =
            '<h1>${te(p['title'])}</h1><table><thead><tr>${(bookletTemplate['mealColumns'] as List).map((c) => '<th>${te(c)}</th>').join()}</tr></thead><tbody>${(rows.isEmpty ? [<String, dynamic>{}] : rows).map((m) => '<tr><td>${te(m['time'] ?? '—')}</td><td><strong>${te(m['name'] ?? m['meal'] ?? 'Meal')}</strong><p>${te(m['food'] ?? m['description'] ?? m['items'] ?? '')}</p><p>${te(m['portion'] ?? '')}</p></td><td>${te(m['rationale'] ?? m['why'] ?? '')}</td><td>${te(m['calories'] ?? '—')}</td></tr>').join()}</tbody></table>';
      case 'thanks':
        body = '<h1>Thank You</h1><p>Your personalised diet plan.</p><p>dietograms</p>';
      default:
        final content =
            sections[p['kind']] ??
            (p['kind'] == 'welcome'
                ? 'Welcome to Dietograms. Your personalised plan brings your meal schedule, nutrition notes and practical guidance together. Review it with your practitioner.'
                : p['kind'] == 'nutritionistNotes'
                ? plan['instructions']
                : p['kind'] == 'closing'
                ? 'Your practitioner can add contact details and feedback information here.'
                : null);
        final paragraphs = (content is List ? content : [content])
            .where((v) => label(v).isNotEmpty)
            .map((v) => '<p>${te(v)}</p>')
            .join();
        body =
            '<h1>${te(p['title'])}</h1>${paragraphs.isEmpty ? '<p>Generated guidance will appear here for practitioner review.</p>' : paragraphs}${slots.map(imageSlot).join()}';
    }
    pages.add(
      '<div class="template-page" data-template-section="${p['id']}">$body</div>',
    );
  }
  return {
    ...plan,
    'documentPages': pages,
    'documentManualBreaks': List.generate(pages.length, (i) => i > 0),
    'style': {
      ...record(plan['style']),
      'font': 'Lato',
      'size': 12,
      'colour': '#679900',
      'textColour': '#303039',
      'pageSize': 'A4',
      'orientation': 'Portrait',
      'margin': 12,
      'logoHeight': 32,
      'logoAlign': 'right',
      'repeatLogo': true,
    },
  };
}
