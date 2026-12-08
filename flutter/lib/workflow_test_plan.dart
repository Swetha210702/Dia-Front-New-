import 'template_library.dart';
import 'workspace.dart';

const workflowTestNotice =
    'WORKFLOW TEST — Illustrative content only. Not a model-generated plan. No credits used.';

/// Explicitly requested, isolated UI test output; never submitted to Workspace.
Record workflowTestPlan(
  Record client, {
  Record input = const {},
  String templateId = 'clinical-v1',
}) {
  final base = <String, dynamic>{
    'id': newId('WORKFLOW-TEST'),
    'clientId': label(client['id']),
    'name': 'Generation test · Editable meal routine',
    'status': 'Draft',
    'version': 1,
    'model': 'Workflow test',
    'cost': 0,
    'days': 7,
    'calories': 1600,
    'created': DateTime.now().toIso8601String().split('T').first,
    'instructions': 'Illustrative layout for testing editing and exports. These meals are not based on the client questionnaire and are not a prescription.',
    'context': {
      'intake': {...input},
    },
    'meals': [
      {
        'time': '08:00',
        'name': 'Breakfast',
        'food': 'Oats, plain yoghurt and fruit',
        'portion': 'Example portion',
        'rationale': 'Illustrative breakfast row',
        'calories': 400,
      },
      {
        'time': '13:00',
        'name': 'Lunch',
        'food': 'Rice, lentils and vegetables',
        'portion': 'Example portion',
        'rationale': 'Illustrative lunch row',
        'calories': 500,
      },
      {
        'time': '16:00',
        'name': 'Snack',
        'food': 'Fruit and unsalted nuts',
        'portion': 'Example portion',
        'rationale': 'Illustrative snack row',
        'calories': 200,
      },
      {
        'time': '19:00',
        'name': 'Dinner',
        'food': 'Chapati, beans and vegetables',
        'portion': 'Example portion',
        'rationale': 'Illustrative dinner row',
        'calories': 500,
      },
    ],
  };
  return markWorkflowTest(
    applySelectedTemplate(base, client, templateId: templateId),
  );
}

Record markWorkflowTest(Record plan) => {
  ...plan,
  'workflowTest': true,
  'style': {...record(plan['style']), 'footerText': workflowTestNotice},
  'documentPages': [
    for (final source in (plan['documentPages'] as List? ?? []))
      '<p data-workflow-test="true"><strong>$workflowTestNotice</strong></p>${label(source).replaceAll(RegExp(r'<p data-workflow-test="true">.*?</p>', dotAll: true), '')}',
  ],
};
