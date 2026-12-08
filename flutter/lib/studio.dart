import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'forms.dart';
import 'fruits.dart';
import 'design.dart';
import 'generation_api.dart';
import 'generation_testing.dart';
import 'report.dart';
import 'screens.dart';
import 'workspace.dart';
import 'template_library.dart';

export 'report.dart' show openReport;

void openIntake(
  BuildContext context,
  Workspace workspace,
  String clientId, {
  Record? revisionPlan,
}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Client assessment')),
        body: IntakeStudio(
          workspace,
          initialClientId: clientId,
          revisionPlan: revisionPlan,
        ),
      ),
    ),
  );
}

class GenerationHistory extends StatelessWidget {
  const GenerationHistory(this.workspace, {super.key, this.clientId});
  final Workspace workspace;
  final String? clientId;
  @override
  Widget build(BuildContext context) {
    final jobs = recent(
      workspace,
      'generations',
    ).where((j) => clientId == null || j['clientId'] == clientId).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          context,
          'Recent generations',
          'Saved status and activity from your generation service.',
        ),
        if (jobs.isEmpty) const Text('No generation activity yet.'),
        for (final j in jobs) GenerationProgress(workspace, j),
      ],
    );
  }
}

class IntakeStudio extends StatefulWidget {
  const IntakeStudio(
    this.workspace, {
    super.key,
    this.initialClientId,
    this.revisionPlan,
    this.initialAnswers,
  });
  final String? initialClientId;
  final Record? revisionPlan, initialAnswers;
  final Workspace workspace;
  @override
  State<IntakeStudio> createState() => _IntakeStudioState();
}

class _IntakeStudioState extends State<IntakeStudio> {
  String search = '', selected = '';
  int step = 0;
  bool saving = false, updateClient = false;
  String validation = '';
  String savedSignature = '';
  String? _requestBody, _requestId, _acceptedJobId, _openedOutputJob;
  final _endpoint = GenerationApi.parseEndpoint(
    GenerationApi.configuredEndpoint,
  );
  Record answers = {};
  Map<String, int> expected = {};
  final form = GlobalKey<FormState>();
  Workspace get workspace => widget.workspace;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || selected.isNotEmpty) return;
      final candidates = workspace
          .list('clients')
          .where((c) => c['status'] != 'Archived');
      final client =
          candidates
              .where((c) => c['id'] == widget.initialClientId)
              .firstOrNull ??
          candidates.firstOrNull;
      if (client != null) select(client);
    });
  }

  Future<void> chooseClient(Record client) async {
    if (saving || selected == client['id']) return;
    if (selected.isNotEmpty &&
        selected != client['id'] &&
        jsonEncode(answers) != savedSignature) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Save this assessment first?'),
          content: const Text(
            'Changing the client will replace unsaved answers.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'discard'),
              child: const Text('Discard changes'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Save and change'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'save' && !await save()) return;
    }
    if (mounted) select(client);
  }

  void select(Record client) {
    final id = label(client['id']);
    final draft = workspace.get('assessments/$id');
    setState(() {
      selected = id;
      _acceptedJobId = null;
      _requestId = _requestBody = null;
      step = ((draft['step'] as num?)?.toInt() ?? 0).clamp(0, intake.length);
      expected = workspace.revisions();
      answers = {
        ...record(client['intake']),
        'clientName': client['name'],
        'gymName': client['gymName'],
        'age': client['age'],
        'gender': client['gender'],
        'height': client['height'],
        'weight': client['weight'],
        'goal': client['goal'],
        'allergies': client['allergies'],
        'medicalHistory': client['conditions'],
        'dietPreference': {
          'Vegetarian': 'Veg',
          'Non-vegetarian': 'Non veg',
          'Eggitarian': 'Egg (eggitarian)',
        }[client['diet']],
        'lifestyle': {
          'Sedentary': 'Sedentary',
          'Lightly active': 'Moderate',
          'Moderately active': 'Moderate',
          'Active': 'Active',
          'Very active': 'Very active',
        }[client['activity']],
        'name': "${label(client['name']).split(' ').first}’s personalised plan",
        'start': DateTime.now().toIso8601String().split('T').first,
        'days': '7',
        'cuisine': client['cuisine'] ?? 'Indian',
        'prep': 'Under 20 minutes',
        'calories': 1800,
        ...record(draft['answers']),
        ...?widget.initialAnswers,
        if (widget.revisionPlan != null) ...{
          ...record(widget.revisionPlan!['input']),
          ...record(record(widget.revisionPlan!['input'])['intake']),
          ...record(widget.revisionPlan!['intake']),
          'parentId': widget.revisionPlan!['id'],
          'revisionReason': '',
        },
        'privacyConsent': false,
        'review': false,
      };
      savedSignature = jsonEncode(answers);
    });
  }

  Future<bool> save({int? nextStep}) async {
    if (selected.isEmpty || saving) return false;
    setState(() => saving = true);
    final path = 'assessments/$selected';
    final nextRevision = (expected[path] ?? 0) + 1;
    final saved = await persist(
      context,
      workspace.action(
        {
          path: {
            'id': selected,
            'answers': {...answers},
            'step': nextStep ?? step,
            'updatedAt': DateTime.now().millisecondsSinceEpoch,
          },
          if (updateClient)
            'clients/$selected': {
              ...workspace.get('clients/$selected'),
              'name': answers['clientName'],
              'gymName': answers['gymName'],
              for (final key in [
                'age',
                'gender',
                'height',
                'weight',
                'goal',
                'allergies',
              ])
                key: answers[key],
              'conditions': answers['medicalHistory'],
              'activity':
                  const {
                    'Sedentary': 'Sedentary',
                    'Moderate': 'Moderately active',
                    'Active': 'Active',
                    'Very active': 'Very active',
                  }[answers['lifestyle']] ??
                  workspace.get('clients/$selected')['activity'],
              'diet':
                  const {
                    'Veg': 'Vegetarian',
                    'Non veg': 'Non-vegetarian',
                    'Egg (eggitarian)': 'Eggitarian',
                  }[answers['dietPreference']] ??
                  workspace.get('clients/$selected')['diet'],
              'intake': {...answers},
            },
        },
        expected,
        action: 'Saved',
        entity: 'Questionnaire',
        title: label(answers['clientName']),
      ),
    );
    if (!mounted) return saved;
    setState(() {
      saving = false;
      if (saved) {
        expected[path] = nextRevision;
        savedSignature = jsonEncode(answers);
        if (updateClient) {
          expected['clients/$selected'] =
              (expected['clients/$selected'] ?? 0) + 1;
        }
        if (nextStep != null) step = nextStep;
      }
    });
    return saved;
  }

  Future<void> generate() async {
    final endpoint = _endpoint;
    final client = workspace.get('clients/$selected');
    if (saving ||
        endpoint == null ||
        client.isEmpty ||
        client['status'] == 'Archived') {
      return;
    }
    final fields = intake.expand((section) => section.$2);
    for (final field in fields) {
      if (field.validate(label(answers[field.key])) != null) {
        message(context, 'Check ${field.title} before generating.');
        return;
      }
    }
    final title = label(answers['name']).trim();
    final date = label(answers['start']);
    final calories = int.tryParse(label(answers['calories']));
    final days = int.tryParse(label(answers['days']));
    if ((answers['parentId'] != null &&
            label(answers['revisionReason']).trim().isEmpty) ||
        title.isEmpty ||
        title.length > 200 ||
        ![7, 14, 28].contains(days) ||
        calories == null ||
        calories < 800 ||
        calories > 5000 ||
        DateTime.tryParse(date)?.toIso8601String().split('T').first != date) {
      message(
        context,
        'Check the plan title, start date, duration and calorie target.',
      );
      return;
    }
    if (answers['privacyConsent'] != true || answers['review'] != true) {
      message(
        context,
        'Confirm client agreement and review the questionnaire before generating.',
      );
      return;
    }
    if (!await save()) return;
    final uid = workspace.uid;
    final input = <String, dynamic>{
      for (final field in fields)
        field.key: field.value(label(answers[field.key])),
      'name': title,
      'start': date,
      'days': days,
      'calories': calories,
      'cuisine': label(answers['cuisine']),
      'prep': label(answers['prep']),
      'instructions': label(answers['instructions']),
      'templateId': label(answers['templateId']).isEmpty
          ? 'clinical-v1'
          : label(answers['templateId']),
      'privacyConsent': true,
      'consentRecordedAt': answers['consentRecordedAt'],
      'review': true,
      if (answers['parentId'] != null) 'parentId': answers['parentId'],
      if (answers['parentId'] != null)
        'revisionReason': label(answers['revisionReason']),
    };
    final signature = jsonEncode([selected, input]);
    if (_requestBody != signature) {
      _requestBody = signature;
      _requestId = newId('REQUEST');
    }
    setState(() => saving = true);
    final api = GenerationApi(endpoint, () => generationToken(uid));
    try {
      final jobId = await api.start(
        requestId: _requestId!,
        clientId: selected,
        workspaceId: workspace.workspaceId,
        input: input,
        templateId: label(input['templateId']),
      );
      if (!mounted) return;
      setState(() {
        _acceptedJobId = jobId;
        step = 5;
        _requestId = _requestBody = null;
      });
      message(
        context,
        'Request accepted. Watch Generation activity for updates.',
      );
    } catch (error) {
      if (!mounted) return;
      message(
        context,
        error is StateError
            ? error.message.toString()
            : 'Could not confirm the request. Retry to check the same request.',
      );
    } finally {
      api.close();
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> advance() async {
    if (form.currentState?.validate() != true) {
      setState(
        () => validation = 'Complete the required answers before continuing.',
      );
      return;
    }
    setState(() => validation = '');
    await save(nextStep: step + 1);
  }

  Widget selector() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        decoration: const InputDecoration(
          labelText: 'Search client name or ID',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (v) => setState(() => search = v),
      ),
      for (final client
          in workspace
              .list('clients')
              .where(
                (c) =>
                    c['status'] != 'Archived' &&
                    '${c['id']} ${c['name']}'.toLowerCase().contains(
                      search.toLowerCase(),
                    ),
              )
              .take(12))
        ListTile(
          selected: selected == client['id'],
          title: Text(label(client['name'])),
          subtitle: Text(label(client['id'])),
          trailing: const Icon(Icons.chevron_right),
          onTap: saving ? null : () => chooseClient(client),
        ),
      if (workspace.list('clients').isEmpty)
        const Text('Add a client in Clients before starting an assessment.'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final required = intake
        .expand((s) => s.$2)
        .where((f) => !f.optional)
        .toList();
    final done =
        required
            .where((f) => f.validate(label(answers[f.key])) == null)
            .length +
        (answers['privacyConsent'] == true ? 1 : 0);
    final total = required.length + 1;
    final entitlement = workspace.get('entitlements/current');
    final jobs = recent(
      workspace,
      'generations',
    ).where((j) => j['clientId'] == selected).toList();
    if (_acceptedJobId != null && _openedOutputJob != _acceptedJobId) {
      final job = workspace.get('generations/$_acceptedJobId');
      final plan = workspace.get('plans/${job['planId']}');
      if (job['status'] == 'Completed' && plan.isNotEmpty) {
        _openedOutputJob = _acceptedJobId;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openReport(context, workspace, plan, preparePdf: true);
        });
      }
    }
    final completion = panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ASSESSMENT COMPLETION',
            style: TextStyle(letterSpacing: 2, fontSize: 11),
          ),
          const SizedBox(height: 16),
          Text(
            '${(done / total * 100).round()}%',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          LinearProgressIndicator(value: done / total),
          const SizedBox(height: 8),
          Text('$done of $total required answers complete'),
          for (final (i, section) in intake.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                section.$2
                        .where((f) => !f.optional)
                        .every((f) => f.validate(label(answers[f.key])) == null)
                    ? Icons.check_circle_outline
                    : Icons.radio_button_unchecked,
                size: 20,
              ),
              title: Text(section.$1, style: const TextStyle(fontSize: 12)),
              onTap: () => setState(() => step = i),
            ),
          const Divider(),
          Text('${entitlement['credits'] ?? 0} available credits'),
          Text('Current tier: ${entitlement['tier'] ?? 'No subscription'}'),
          const Text(
            '1 credit per completed output',
            style: TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 16),
          const Text(
            'Enter “None” when a required question does not apply. Review allergies, medical history and agreement before generation.',
          ),
        ],
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (step == 0 || selected.isEmpty) panel(selector()),
        if (selected.isNotEmpty) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(label(answers['clientName'])),
                subtitle: Text(
                  '$selected · ${entitlement['tier'] ?? 'No active tier'}',
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: saving ? null : () => setState(() => step = 0),
                  child: const Text('Change client'),
                ),
              ),
            ],
          ),
          if (validation.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                validation,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (step < 4)
            panel(
              Form(
                key: form,
                onChanged: () => setState(() {}),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${step + 1}. ${intake[step].$1}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      const [
                        'Start with the client’s details and the outcome they want to achieve.',
                        'Understand their daily routine, schedule and activity.',
                        'Record health context for practitioner review. Enter None where appropriate.',
                        'Build around their current meals, restrictions and preferences.',
                      ][step],
                    ),
                    const SizedBox(height: 20),
                    Fields(
                      intake[step].$2,
                      answers,
                      choices: true,
                      key: ValueKey('$selected/$step'),
                    ),
                  ],
                ),
              ),
            ),
          if (step == 4) ...[
            for (final (i, section) in intake.indexed)
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            section.$1,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => step = i),
                          child: const Text('Edit'),
                        ),
                      ],
                    ),
                    for (final f in section.$2)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          '${f.title}: ${label(answers[f.key]).isEmpty ? 'Not entered' : answers[f.key]}',
                        ),
                      ),
                  ],
                ),
              ),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Plan settings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue:
                        documentTemplates.any(
                          (t) => t['id'] == answers['templateId'],
                        )
                        ? label(answers['templateId'])
                        : 'clinical-v1',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Document template',
                    ),
                    items: [
                      for (final template in documentTemplates)
                        DropdownMenuItem(
                          value: label(template['id']),
                          child: Text(label(template['name'])),
                        ),
                    ],
                    onChanged: saving
                        ? null
                        : (value) =>
                              setState(() => answers['templateId'] = value),
                  ),
                  const SizedBox(height: 16),
                  Fields(const [
                    Field('name', 'Plan title'),
                    Field('start', 'Start date', date: true),
                    Field(
                      'days',
                      'Duration (days)',
                      options: ['7', '14', '28'],
                    ),
                    Field(
                      'calories',
                      'Daily calorie target (kcal)',
                      min: 800,
                      max: 5000,
                    ),
                    Field('cuisine', 'Preferred cuisine', optional: true),
                    Field(
                      'prep',
                      'Preparation time',
                      options: [
                        'Under 20 minutes',
                        'Under 40 minutes',
                        'Flexible',
                      ],
                    ),
                    Field(
                      'instructions',
                      'Practitioner instructions',
                      lines: 3,
                      optional: true,
                    ),
                  ], answers),
                  if (answers['parentId'] != null)
                    Fields(const [
                      Field('revisionReason', 'Reason for revision', lines: 2),
                    ], answers),
                  Text(
                    'Generation uses your current subscription: ${entitlement['tier'] ?? 'None'}. The service confirms tier and credits.',
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: updateClient,
                    onChanged: saving
                        ? null
                        : (v) => setState(() => updateClient = v == true),
                    title: const Text(
                      'Also save updated questionnaire details to the client record',
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: answers['review'] == true,
                    onChanged: saving
                        ? null
                        : (v) => setState(() => answers['review'] = v == true),
                    title: const Text(
                      'I have reviewed the client’s responses.',
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: answers['privacyConsent'] == true,
                    onChanged: saving
                        ? null
                        : (v) => setState(() {
                            answers['privacyConsent'] = v == true;
                            if (v == true) {
                              answers['consentRecordedAt'] = DateTime.now()
                                  .toUtc()
                                  .toIso8601String();
                            } else {
                              answers.remove('consentRecordedAt');
                            }
                          }),
                    title: const Text(
                      'The client has agreed to the privacy policy and terms.',
                    ),
                  ),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () => launchUrl(
                          Uri.https('dietograms.com', '/privacy-policy/'),
                        ),
                        child: const Text('Privacy policy'),
                      ),
                      TextButton(
                        onPressed: () => launchUrl(
                          Uri.https('dietograms.com', '/terms-conditions/'),
                        ),
                        child: const Text('Terms and conditions'),
                      ),
                    ],
                  ),
                  FilledButton(
                    onPressed:
                        saving ||
                            _endpoint == null ||
                            jobs.any(
                              (j) =>
                                  ['Queued', 'Running'].contains(j['status']),
                            ) ||
                            _acceptedJobId != null
                        ? null
                        : generate,
                    child: Text(saving ? 'Saving…' : 'Generate diet plan'),
                  ),
                  if (_endpoint == null) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'The model service is not connected. You can save the questionnaire or run a labelled workflow test without using credits.',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed:
                          saving || workspace.get('clients/$selected').isEmpty
                          ? null
                          : () => chooseGenerationTest(
                              context,
                              workspace,
                              workspace.get('clients/$selected'),
                              input: {...answers},
                              templateId: label(answers['templateId']).isEmpty
                                  ? 'clinical-v1'
                                  : label(answers['templateId']),
                            ),
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Test generation & editor'),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (step == 5) ...[
            heading(
              context,
              'Generation',
              'Live updates reported by the generation service.',
            ),
            if (jobs.isEmpty)
              panel(
                Text(
                  _acceptedJobId == null ? 'No generation activity yet.' : 'Request accepted. Waiting for the first server update.',
                ),
              ),
            for (final job in jobs) GenerationProgress(workspace, job),
            OutlinedButton(
              onPressed: () => setState(() {
                step = 4;
                _acceptedJobId = null;
              }),
              child: const Text('Review assessment / retry'),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (step > 0)
                OutlinedButton(
                  onPressed: saving ? null : () => setState(() => step--),
                  child: const Text('Back'),
                ),
              OutlinedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (await save() && context.mounted) {
                          message(
                            context,
                            'Questionnaire saved. You can resume it from this client.',
                          );
                          if (Navigator.canPop(context)) Navigator.pop(context);
                        }
                      },
                child: const Text('Save & exit'),
              ),
              if (step < 4)
                FilledButton(
                  onPressed: saving ? null : advance,
                  child: Text(
                    saving
                        ? 'Saving…'
                        : step == 3
                        ? 'Review answers'
                        : 'Save & continue',
                  ),
                ),
              if (step == 4)
                OutlinedButton(
                  onPressed: saving ? null : () => save(),
                  child: const Text('Save questionnaire'),
                ),
            ],
          ),
        ],
      ],
    );
    return Screen([
      const Text(
        'DIA / PROFESSIONAL',
        style: TextStyle(letterSpacing: 2, fontSize: 11),
      ),
      const SizedBox(height: 10),
      heading(
        context,
        'Questionnaire for a customised diet plan',
        'A plan built around their real needs, routines, and preferences.',
      ),
      if (_endpoint == null && selected.isNotEmpty) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: saving
                ? null
                : () => chooseGenerationTest(
                    context,
                    workspace,
                    workspace.get('clients/$selected'),
                    input: {...answers},
                    templateId: label(answers['templateId']).isEmpty
                        ? 'clinical-v1'
                        : label(answers['templateId']),
                  ),
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Run generation test'),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Optional simulated run: try all four stages and the editor without a model call or credit charge.',
        ),
        const SizedBox(height: 16),
      ],
      Container(
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CLIENT ASSESSMENT',
                      style: TextStyle(
                        color: Color(0xff5d6b63),
                        letterSpacing: 2,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Better input. More personal plans.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Understand their needs, review their routine, and create a plan around the person.',
                      style: TextStyle(color: Color(0xff5d6b63)),
                    ),
                  ],
                ),
              ),
              if (box.maxWidth > 750) ...[
                const SizedBox(width: 30),
                Transform.rotate(
                  angle: .07,
                  child: Container(
                    width: 170,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DIETOGRAMS / PROFESSIONAL',
                          style: TextStyle(
                            fontSize: 7,
                            color: Theme.of(context).colorScheme.onSurface,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'CLIENT ASSESSMENT',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Divider(color: gold, thickness: 2),
                        Text(
                          'Personal details\nDaily routine\nMedical history\nFood preferences',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 9,
                            height: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (i, title) in const [
              'Personal',
              'Routine',
              'Medical',
              'Food habits',
              'Review & generate',
              'Generation',
            ].indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('${i + 1}. $title'),
                  selected: step == i,
                  onSelected: saving || selected.isEmpty
                      ? null
                      : (_) => setState(() => step = i),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 950
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: content),
                  const SizedBox(width: 20),
                  SizedBox(width: 280, child: completion),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Assessment completion · ${(done / total * 100).round()}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text('$done / $total'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: done / total),
                        const SizedBox(height: 8),
                        Text(
                          '${entitlement['credits'] ?? 0} credits · ${entitlement['tier'] ?? 'No active subscription'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  content,
                  ExpansionTile(
                    title: const Text('Assessment completion details'),
                    children: [completion],
                  ),
                ],
              ),
      ),
    ]);
  }
}

Future<String?> generationToken(String uid) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user?.uid != uid) return null;
  final token = await user?.getIdToken();
  return FirebaseAuth.instance.currentUser?.uid == uid ? token : null;
}

class GenerationProgress extends StatelessWidget {
  const GenerationProgress(this.workspace, this.job, {super.key});
  final Workspace workspace;
  final Record job;
  static const phases = [
    'Request accepted',
    'Checking client details',
    'Preparing dietary requirements',
    'Generating meal structure',
    'Formatting the plan',
    'Ready for practitioner review',
  ];
  Future<void> cancel(BuildContext context, Uri endpoint) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel generation?'),
        content: const Text(
          'The server will report the final status and settle any credits.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep running'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel generation'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final api = GenerationApi(endpoint, () => generationToken(workspace.uid));
    try {
      await api.cancel(label(job['id']), workspaceId: workspace.workspaceId);
      if (context.mounted) message(context, 'Cancellation requested.');
    } catch (error) {
      if (context.mounted) {
        message(
          context,
          error is StateError
              ? error.message.toString()
              : 'Could not request cancellation.',
        );
      }
    } finally {
      api.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final custom = job['phases'];
    final reportedPhases = custom is List && custom.isNotEmpty
        ? custom.map((p) => p is Map ? label(p['title']) : label(p)).toList()
        : phases;
    final input = record(job['input']);
    final stage = ((job['stage'] as num?)?.toInt() ?? 0).clamp(
      0,
      reportedPhases.length - 1,
    );
    final complete = job['status'] == 'Completed';
    final endpoint = GenerationApi.parseEndpoint(
      GenerationApi.configuredEndpoint,
    );
    final plan = workspace.get('plans/${job['planId']}');
    return Card(
      child: ExpansionTile(
        initiallyExpanded: ['Queued', 'Running'].contains(job['status']),
        title: Text(
          '${job['status'] ?? 'Queued'} · ${job['model'] ?? 'Generation'}',
        ),
        subtitle: Text(
          label(job['phaseTitle']).isEmpty
              ? reportedPhases[stage]
              : label(job['phaseTitle']),
        ),
        children: [
          ListTile(
            title: Text(
              label(workspace.get('clients/${job['clientId']}')['name']),
            ),
            subtitle: Text(
              '${job['clientId']} · ${input['name'] ?? ''}\n${input['calories'] ?? '—'} kcal / day · ${input['days'] ?? '—'} days\nAllergies: ${input['allergies'] ?? record(input['intake'])['allergies'] ?? 'Review assessment'}',
            ),
          ),
          if (label(job['error']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                label(job['error']),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (['Queued', 'Running'].contains(job['status']))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: FruitLoader()),
            ),
          LinearProgressIndicator(
            value: complete
                ? 1
                : job['progress'] is num
                ? ((job['progress'] as num).toDouble() / 100).clamp(0, .99)
                : null,
          ),
          for (final (index, phase) in reportedPhases.indexed)
            ListTile(
              leading: Icon(
                index < stage || complete
                    ? Icons.check_circle_outline
                    : index == stage
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(phase),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => showAssessment(context, {'input': input}),
                child: const Text('View assessment'),
              ),
              if ([
                'Failed',
                'Cancelled',
                'Needs attention',
              ].contains(job['status']))
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('Review and retry')),
                        body: IntakeStudio(
                          workspace,
                          initialClientId: label(job['clientId']),
                          initialAnswers: input,
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Review & retry with current subscription'),
                ),
              if (['Queued', 'Running'].contains(job['status']))
                TextButton(
                  onPressed: () => message(
                    context,
                    'You can navigate away. Generation continues on the server; reopen it from recent generations.',
                  ),
                  child: const Text('Continue in background'),
                ),
            ],
          ),
          if (plan.isNotEmpty) ...[
            const Text('Your draft at a glance'),
            for (final meal in (plan['meals'] as List? ?? []).map(record))
              ListTile(
                title: Text(label(meal['name'])),
                subtitle: Text(label(meal['food'] ?? meal['description'])),
                trailing: Text('${meal['calories'] ?? '—'} kcal'),
              ),
          ],
          for (final event in (job['events'] as List? ?? []).map(record))
            ListTile(
              title: Text(label(event['title'])),
              subtitle: Text(label(event['detail'])),
            ),
          if (endpoint != null && ['Queued', 'Running'].contains(job['status']))
            TextButton(
              onPressed: () => cancel(context, endpoint),
              child: const Text('Cancel generation'),
            ),
          if (plan.isNotEmpty)
            TextButton(
              onPressed: () => openReport(context, workspace, plan),
              child: const Text('Open report'),
            ),
        ],
      ),
    );
  }
}

class Plans extends StatefulWidget {
  const Plans(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<Plans> createState() => _PlansState();
}

class _PlansState extends State<Plans> {
  String search = '', status = 'All';
  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final plans = workspace
        .list('plans')
        .where(
          (plan) =>
              (status == 'All' || plan['status'] == status) &&
              '${plan['name']} ${plan['clientId']} ${workspace.get('clients/${plan['clientId']}')['name'] ?? ''}'
                  .toLowerCase()
                  .contains(search.trim().toLowerCase()),
        );
    return Screen([
      heading(
        context,
        'Diet plans',
        'Review, customise and export your reports.',
      ),
      TextField(
        onChanged: (value) => setState(() => search = value),
        decoration: const InputDecoration(
          labelText: 'Search plan or client',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          for (final value in ['All', 'Draft', 'Published'])
            ChoiceChip(
              label: Text(value),
              selected: status == value,
              onSelected: (_) => setState(() => status = value),
            ),
        ],
      ),
      if (plans.isEmpty) panel(const Text('No matching diet plans.')),
      for (final plan in plans)
        Card(
          child: ListTile(
            title: Text(label(plan['name'])),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${plan['clientId']} · ${plan['status']} · ${plan['model']} · v${plan['version'] ?? 1}',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => openClient(
                        context,
                        workspace,
                        label(plan['clientId']),
                        tab: 4,
                      ),
                      child: const Text('Plan history'),
                    ),
                    TextButton(
                      onPressed: () => openIntake(
                        context,
                        workspace,
                        label(plan['clientId']),
                        revisionPlan: plan,
                      ),
                      child: const Text('Revise plan'),
                    ),
                    TextButton(
                      onPressed: () => showAssessment(context, plan),
                      child: const Text('Questionnaire'),
                    ),
                  ],
                ),
              ],
            ),
            onTap: () => openReport(context, workspace, plan),
            trailing: !workspace.isOwner
                ? null
                : IconButton(
                    tooltip: 'Move to trash',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => trash(context, workspace, 'plans', plan),
                  ),
          ),
        ),
    ]);
  }
}
