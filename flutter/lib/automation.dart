import 'package:flutter/material.dart';

import 'design.dart';
import 'forms.dart';
import 'workspace.dart';
import 'studio.dart';

class FollowUpSettings extends StatefulWidget {
  const FollowUpSettings(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<FollowUpSettings> createState() => _FollowUpSettingsState();
}

class _FollowUpSettingsState extends State<FollowUpSettings> {
  late Record draft;
  late Map<String, int> expected;
  bool saving = false;
  final form = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    draft = {
      'enabled': false,
      'mode': 'remind',
      'time': '09:00',
      'followups': true,
      'followupDays': 14,
      'clientIds': <String>[],
      ...widget.workspace.get('settings/automation'),
    }..remove('id');
    expected = widget.workspace.revisions();
  }

  Future<void> save() async {
    if (form.currentState?.validate() != true || saving) return;
    setState(() => saving = true);
    final saved = await persist(
      context,
      widget.workspace.save({
        'settings/automation': {
          ...draft,
          'runs': draft['runs'] ?? <String, Object>{},
        },
      }, expected),
    );
    if (!mounted) return;
    if (saved) {
      expected['settings/automation'] =
          (expected['settings/automation'] ?? 0) + 1;
    }
    setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final clients = widget.workspace
        .list('clients')
        .where((c) => c['status'] == 'Active')
        .toList();
    final theme = Theme.of(context);
    final profile = record(widget.workspace.get('settings/profile')['profile']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'FOLLOW-UP AUTOMATION',
                style: theme.textTheme.bodySmall?.copyWith(letterSpacing: 3),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 20,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Keep their next step on schedule.',
                    style: theme.textTheme.titleLarge,
                  ),
                  StatusPill(
                    draft['enabled'] == true ? 'Enabled' : 'Not configured',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Choose which clients to follow up with and what should happen at month end.',
              ),
              const SizedBox(height: 20),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: draft['enabled'] == true,
                onChanged: saving
                    ? null
                    : (value) => setState(() => draft['enabled'] = value),
                title: const Text(
                  'Enable scheduled follow-ups and month-end triggers',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              ResponsiveGrid(
                minWidth: 260,
                maxColumns: 2,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: draft['mode'] == 'generate'
                        ? 'generate'
                        : 'remind',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Month-end action',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'remind',
                        child: Text(
                          'Notify me to review',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'generate',
                        child: Text(
                          'Create a draft diet plan',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: saving
                        ? null
                        : (value) => setState(() => draft['mode'] = value),
                  ),
                  TextFormField(
                    initialValue: label(draft['time']),
                    decoration: const InputDecoration(
                      labelText: 'Trigger time *',
                      hintText: 'HH:mm',
                      suffixIcon: Icon(Icons.schedule, size: 19),
                    ),
                    validator: (value) => const Field(
                      'time',
                      'Time',
                      time: true,
                    ).validate(value ?? ''),
                    onChanged: (value) => draft['time'] = value,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Runs on the last day of each month at the selected time (${profile['timezone'] ?? 'your practice time zone'}). Automatic plans stay as drafts and use your available credits.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 20),
              Text(
                'Clients included in the schedule',
                style: theme.textTheme.titleSmall,
              ),
              if (clients.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Add a client to include them in the schedule.'),
                ),
              for (final client in clients)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: (draft['clientIds'] as List).contains(client['id']),
                  title: Text(label(client['name'])),
                  subtitle: Text(label(client['id'])),
                  onChanged: saving
                      ? null
                      : (checked) => setState(() {
                          final ids = List<String>.from(
                            draft['clientIds'] as List,
                          );
                          if (checked == true) {
                            if (!ids.contains(client['id'])) {
                              ids.add(label(client['id']));
                            }
                          } else {
                            ids.remove(client['id']);
                          }
                          draft['clientIds'] = ids;
                        }),
                ),
              const SizedBox(height: 24),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: draft['followups'] == true,
                onChanged: saving
                    ? null
                    : (value) => setState(() => draft['followups'] = value),
                title: const Text(
                  'Notify me when a client has not checked in',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: TextFormField(
                    initialValue: label(draft['followupDays']),
                    decoration: const InputDecoration(
                      labelText: 'Days since last check-in *',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) => const Field(
                      'days',
                      'Days',
                      min: 1,
                      max: 365,
                      whole: true,
                    ).validate(value ?? ''),
                    onChanged: (value) =>
                        draft['followupDays'] = int.tryParse(value) ?? value,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Scheduled execution requires a connected scheduling service.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              if (record(widget.workspace.get('settings/automation')['runs'])
                  .isNotEmpty)
                ExpansionTile(
                  title: const Text('Recent trigger activity'),
                  children: [
                    for (final entry in record(
                      widget.workspace.get('settings/automation')['runs'],
                    ).entries.toList().reversed.take(8))
                      ListTile(
                        title: Text(
                          label(record(entry.value)['clientName'] ?? entry.key),
                        ),
                        subtitle: Text(label(record(entry.value)['message'])),
                        trailing:
                            record(entry.value)['status'] == 'Needs attention'
                            ? TextButton(
                                onPressed: () => openIntake(
                                  context,
                                  widget.workspace,
                                  label(
                                    record(entry.value)['clientId'] ??
                                        entry.key,
                                  ),
                                ),
                                child: const Text('Review assessment'),
                              )
                            : Text(label(record(entry.value)['status'])),
                      ),
                  ],
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(saving ? 'Saving…' : 'Save schedule'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
