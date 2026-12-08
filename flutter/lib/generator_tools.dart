import 'package:flutter/material.dart';

import 'workspace.dart';
import 'screens.dart';
import 'report.dart';
import 'generation_testing.dart';

class DietPlanEditorTab extends StatelessWidget {
  const DietPlanEditorTab(this.workspace, {super.key});
  final Workspace workspace;
  @override
  Widget build(BuildContext context) => Screen([
    heading(
      context,
      'Diet plan editor',
      'Open a plan in the document editor to format, review, publish or export it.',
    ),
    Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed:
            workspace
                .list('clients')
                .where((c) => c['status'] != 'Archived')
                .isEmpty
            ? null
            : () => chooseEditorTest(context, workspace),
        icon: const Icon(Icons.edit_document),
        label: const Text('Open editor test'),
      ),
    ),
    const SizedBox(height: 16),
    if (workspace.list('plans').isEmpty)
      panel(
        const Text(
          'No saved plans yet. Open an editor test to try the tools now, or create a plan once your model is connected.',
        ),
      ),
    for (final plan in workspace.list('plans').reversed)
      Card(
        child: ListTile(
          leading: const Icon(Icons.edit_document),
          title: Text(
            label(plan['name']).isEmpty
                ? label(plan['id'])
                : label(plan['name']),
          ),
          subtitle: Text(
            '${label(workspace.get("clients/${plan['clientId']}")['name'])} · ${label(plan['status'])} · Version ${label(plan['version'])}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openReport(context, workspace, plan),
        ),
      ),
  ]);
}

class PersonalSettings extends StatelessWidget {
  const PersonalSettings(
    this.workspace, {
    super.key,
    this.onTheme,
    this.onTour,
    this.onSignOut,
  });
  final Workspace workspace;
  final VoidCallback? onTheme, onTour, onSignOut;
  @override
  Widget build(BuildContext context) => Screen([
    heading(
      context,
      'Personal settings',
      'Manage your appearance and account.',
    ),
    panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Signed-in account',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            workspace.displayName.isEmpty
                ? workspace.roleLabel
                : workspace.displayName,
          ),
          if (workspace.accountEmail.isNotEmpty) Text(workspace.accountEmail),
          const Text('Diet plan generator'),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Workspace theme'),
            subtitle: const Text('Choose light or dark for this device.'),
            trailing: OutlinedButton(
              onPressed: onTheme,
              child: const Text('Switch theme'),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Workspace tour'),
            trailing: OutlinedButton(
              onPressed: onTour,
              child: const Text('Start tour'),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: onSignOut,
              child: const Text('Sign out'),
            ),
          ),
        ],
      ),
    ),
  ]);
}
