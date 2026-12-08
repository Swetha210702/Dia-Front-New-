import 'package:flutter/material.dart';

import 'workspace.dart';
import 'screens.dart';
import 'forms.dart';
import 'design.dart';
import 'business_data.dart';
import 'generator_data.dart';
import 'website_business.dart'
    show websiteTable, section, cell, webMetric, businessNotice, filterChoice;
import 'sales_metrics.dart' show validBusinessMonth;

class GeneratorMonitor extends StatefulWidget {
  const GeneratorMonitor(this.workspace, {super.key, this.onUsage});
  final Workspace workspace;
  final VoidCallback? onUsage;
  @override
  State<GeneratorMonitor> createState() => _GeneratorMonitorState();
}

class _GeneratorMonitorState extends State<GeneratorMonitor> {
  String generator = '', month = '';
  Workspace get w => widget.workspace;
  Future<void> assign(Record c) async {
    final choices = {'': 'Unassigned', ...activeGenerators(w)};
    final current = label(c['assignedGeneratorId']);
    final values = await editFields(
      context,
      'Assign diet plan generator',
      [
        Field(
          'generatorId',
          'Responsible diet plan generator',
          optional: true,
          options: choices.keys.toList(),
          optionLabels: choices,
        ),
      ],
      {'generatorId': choices.containsKey(current) ? current : ''},
    );
    if (values != null && mounted) {
      await persist(
        context,
        assignClientGenerator(w, label(c['id']), label(values['generatorId'])),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!w.isOwner) return const Center(child: Text('Owner access required.'));
    final people = businessPeople(w),
        stats = GeneratorStats(w, actor: generator, month: month),
        members = w.list('members');
    return Screen([
      heading(
        context,
        'Team overview',
        'Monitor client assignments, completed plans, credits and progress across your team.',
      ),
      businessNotice(context, w),
      Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 600
                ? double.infinity
                : 200,
            child: TextFormField(
              decoration: const InputDecoration(
                labelText: 'Activity month',
                hintText: 'YYYY-MM · all if blank',
              ),
              onChanged: (v) {
                if (v.isEmpty || validBusinessMonth(v)) {
                  setState(() => month = v);
                }
              },
            ),
          ),
          filterChoice('Diet plan generator', generator, {
            '': 'Everyone',
            ...people,
          }, (v) => setState(() => generator = v)),
        ],
      ),
      const SizedBox(height: 20),
      const Text(
        'Assignments show current responsibility. Activity and consumption follow the selected month. All generators can access all practice clients.',
        style: TextStyle(fontSize: 12),
      ),
      const SizedBox(height: 20),
      ResponsiveGrid(
        minWidth: 170,
        children: [
          webMetric(
            context,
            'Assigned clients',
            '${stats.clients.where((c) => label(c['assignedGeneratorId']).isNotEmpty).length}',
            '',
          ),
          webMetric(
            context,
            'Generated plans',
            '${stats.generated}',
            'Distinct completed model plans',
          ),
          webMetric(
            context,
            'Credits used',
            '${stats.usage.credits}',
            'Confirmed completed output charges',
          ),
          webMetric(
            context,
            'Check-ins recorded',
            '${stats.checkins}',
            'For clients in this selection',
          ),
        ],
      ),
      section(
        context,
        'Generator workload & activity',
        websiteTable(
          [
            'GENERATOR',
            'STATUS',
            'ASSIGNED CLIENTS',
            'GENERATED PLANS',
            'MODEL REQUESTS',
            'CREDITS',
            'CLIENT CHECK-INS',
          ],
          [
            for (final m in members)
              if (generator.isEmpty || m['id'] == generator) row(m),
          ],
        ),
      ),
      section(
        context,
        'Client assignments & progress',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Progress belongs to the client, regardless of which team member recorded the check-in.',
            ),
            const SizedBox(height: 16),
            websiteTable(
              [
                'CLIENT',
                'ASSIGNED GENERATOR',
                'STATUS',
                'LATEST CHECK-IN',
                'WEIGHT',
                'CHANGE',
                'ADHERENCE',
                'ACTION',
              ],
              [for (final c in stats.clients) clientRow(c, people)],
            ),
          ],
        ),
      ),
      section(
        context,
        'Credit usage detail',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Review confirmed output credits and the remaining practice balance.',
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: widget.onUsage,
              child: const Text('Open credits'),
            ),
          ],
        ),
      ),
    ]);
  }

  List<Widget> row(Record m) {
    final s = GeneratorStats(w, actor: label(m['id']), month: month);
    return [
      cell(m['name']),
      StatusPill(m['active'] == true ? 'Active' : 'Revoked'),
      cell(s.clients.length),
      cell(s.generated),
      cell(s.usage.records.length),
      cell(s.usage.credits),
      cell(s.checkins),
    ];
  }

  List<Widget> clientRow(Record c, Map<String, String> people) {
    final p = progressFor(w, label(c['id'])), last = record(p['last']);
    final change = p['change'] as num?;
    return [
      cell('${c['name']}\n${c['id']}'),
      cell(people[c['assignedGeneratorId']] ?? 'Unassigned'),
      StatusPill(label(c['status'])),
      cell(last['date'] ?? 'No check-ins'),
      cell(last.isEmpty ? '—' : '${last['weight']} kg'),
      cell(
        change == null
            ? '—'
            : '${change > 0 ? '+' : ''}${change.toStringAsFixed(1)} kg',
      ),
      cell(last.isEmpty ? '—' : '${last['adherence']}%'),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton(
            onPressed: () => assign(c),
            child: const Text('Assign / reassign'),
          ),
          TextButton(
            onPressed: () => openClient(context, w, label(c['id'])),
            child: const Text('Open client'),
          ),
        ],
      ),
    ];
  }
}

class GeneratorActivitySummary extends StatelessWidget {
  const GeneratorActivitySummary(this.workspace, this.onOpen, {super.key});
  final Workspace workspace;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final w = workspace, s = GeneratorStats(w, actor: w.isOwner ? '' : w.uid);
    return section(
      context,
      w.isOwner ? 'Team generation at a glance' : 'Your generation activity',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResponsiveGrid(
            minWidth: 160,
            children: [
              webMetric(
                context,
                'Assigned clients',
                '${s.clients.where((c) => label(c['assignedGeneratorId']).isNotEmpty).length}',
                '',
              ),
              webMetric(context, 'Generated plans', '${s.generated}', ''),
              webMetric(context, 'Credits used', '${s.usage.credits}', ''),
              webMetric(context, 'Client check-ins', '${s.checkins}', ''),
            ],
          ),
          if (!w.isOwner)
            const Text(
              'Assignments identify responsibility. You can still work with all practice clients.',
            ),
          if (!w.isOwner) ...[
            const SizedBox(height: 16),
            websiteTable(
              ['YOUR ASSIGNED CLIENTS', 'LATEST CHECK-IN', 'STATUS', 'ACTION'],
              [
                for (final c in s.clients)
                  [
                    cell(c['name']),
                    cell(
                      record(progressFor(w, label(c['id']))['last'])['date'] ??
                          'No check-ins',
                    ),
                    StatusPill(label(c['status'])),
                    OutlinedButton(
                      onPressed: () => openClient(context, w, label(c['id'])),
                      child: const Text('Open client'),
                    ),
                  ],
              ],
              empty: 'No clients assigned yet. You can still work with all practice clients.',
            ),
          ],
        ],
      ),
      action: TextButton(
        onPressed: onOpen,
        child: Text(w.isOwner ? 'View team overview →' : 'View your credits →'),
      ),
    );
  }
}
