import 'dart:async';

import 'package:flutter/material.dart';

import 'fruits.dart';
import 'report.dart';
import 'template_library.dart';
import 'workflow_test_plan.dart';
import 'workspace.dart';

const workflowTestPhases = [
  (
    'Checking assessment',
    'Checking the document workflow with your selected client.',
  ),
  (
    'Preparing meal structure',
    'Building an illustrative meal table for layout testing.',
  ),
  (
    'Formatting document',
    'Placing headings, tables and client details in the template.',
  ),
  (
    'Preparing editor',
    'Opening the editable test output. No model call or credit charge.',
  ),
];

void openGenerationTest(
  BuildContext context,
  Workspace workspace,
  Record client, {
  Record input = const {},
  String templateId = 'clinical-v1',
}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => GenerationTestScreen(
        workspace,
        client,
        input: input,
        templateId: templateId,
      ),
    ),
  );
}

class GenerationTestScreen extends StatefulWidget {
  const GenerationTestScreen(
    this.workspace,
    this.client, {
    super.key,
    this.input = const {},
    this.templateId = 'clinical-v1',
    this.stageDuration = const Duration(milliseconds: 1400),
  });
  final Workspace workspace;
  final Record client, input;
  final String templateId;
  final Duration stageDuration;
  @override
  State<GenerationTestScreen> createState() => _GenerationTestScreenState();
}

class _GenerationTestScreenState extends State<GenerationTestScreen> {
  Timer? timer;
  int stage = 0;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(widget.stageDuration, (_) {
      if (!mounted) return;
      if (stage < 3) {
        setState(() => stage++);
        return;
      }
      timer?.cancel();
      final output = workflowTestPlan(
        widget.client,
        input: widget.input,
        templateId: widget.templateId,
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              ReportEditor(widget.workspace, output, testSession: true),
        ),
      );
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Generation workflow test')),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel test'),
        ),
      ),
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Simulated generation',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          const Text(
            'This is an optional workflow test. No model is running, no credits are used, and the output is not saved to your practice.',
          ),
          const SizedBox(height: 20),
          Text(
            label(widget.client['name']),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          const Center(child: FruitLoader()),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: (stage + 1) / 4),
          const SizedBox(height: 12),
          Text(
            'Stage ${stage + 1} of 4',
            key: const ValueKey('workflow-test-stage'),
          ),
          for (final (index, phase) in workflowTestPhases.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                index < stage
                    ? Icons.check_circle_outline
                    : index == stage
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(phase.$1),
              subtitle: Text(phase.$2),
            ),
        ],
      ),
    ),
  );
}

Future<void> chooseEditorTest(BuildContext context, Workspace workspace) =>
    chooseWorkflowTest(context, workspace);

Future<void> chooseGenerationTest(
  BuildContext context,
  Workspace workspace,
  Record client, {
  Record input = const {},
  String templateId = 'clinical-v1',
}) => chooseWorkflowTest(
  context,
  workspace,
  runStages: true,
  initialClientId: label(client['id']),
  input: input,
  initialTemplateId: templateId,
);

Future<void> chooseWorkflowTest(
  BuildContext context,
  Workspace workspace, {
  bool runStages = false,
  String? initialClientId,
  Record input = const {},
  String initialTemplateId = 'clinical-v1',
}) async {
  final clients = workspace
      .list('clients')
      .where((c) => c['status'] != 'Archived')
      .toList();
  if (clients.isEmpty) return;
  var clientId = clients.any((c) => c['id'] == initialClientId)
      ? initialClientId!
      : label(clients.first['id']);
  var templateId = documentTemplates.any((t) => t['id'] == initialTemplateId)
      ? initialTemplateId
      : 'clinical-v1';
  final start = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(runStages ? 'Generation test' : 'Open editor test'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Try templates, text, tables, images and exports with clearly labelled illustrative content. Nothing is saved to your practice and no credits are used.',
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: clientId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Client'),
                items: [
                  for (final client in clients)
                    DropdownMenuItem(
                      value: label(client['id']),
                      child: Text(
                        label(client['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => clientId = v!),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: templateId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Document template',
                ),
                items: [
                  for (final t in documentTemplates)
                    DropdownMenuItem(
                      value: label(t['id']),
                      child: Text(
                        label(t['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => templateId = v!),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(runStages ? 'Start test' : 'Open editor'),
          ),
        ],
      ),
    ),
  );
  if (start == true && context.mounted) {
    final client = clients.firstWhere((c) => c['id'] == clientId);
    if (runStages) {
      openGenerationTest(
        context,
        workspace,
        client,
        input: input,
        templateId: templateId,
      );
      return;
    }
    final output = workflowTestPlan(client, templateId: templateId);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReportEditor(workspace, output, testSession: true),
      ),
    );
  }
}
