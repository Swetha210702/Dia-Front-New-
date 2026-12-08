import 'package:flutter/material.dart';

import 'design.dart';
import 'forms.dart';
import 'screens.dart';
import 'workspace.dart';
import 'sales_data.dart';
import 'sales_metrics.dart';

Future<bool> salesAction(
  BuildContext context,
  Future<void> Function() action,
) => persist(context, Future<void>.sync(action));
Widget salesMetric(
  BuildContext context,
  String title,
  String value,
  String caption,
) => panel(
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 10),
      Text(value, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 6),
      Text(caption, style: Theme.of(context).textTheme.bodySmall),
    ],
  ),
);
Widget monthControl(
  BuildContext context,
  String month,
  ValueChanged<String> onChange,
) => Wrap(
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    IconButton(
      tooltip: 'Previous month',
      onPressed: () {
        final d = DateTime.parse('$month-01');
        onChange(businessMonth(DateTime(d.year, d.month - 1)));
      },
      icon: const Icon(Icons.chevron_left),
    ),
    Text(month, style: const TextStyle(fontWeight: FontWeight.w700)),
    IconButton(
      tooltip: 'Next month',
      onPressed: () {
        final d = DateTime.parse('$month-01');
        onChange(businessMonth(DateTime(d.year, d.month + 1)));
      },
      icon: const Icon(Icons.chevron_right),
    ),
  ],
);

class SalesSummary extends StatefulWidget {
  const SalesSummary(this.workspace, {super.key, this.onOpen});
  final Workspace workspace;
  final VoidCallback? onOpen;
  @override
  State<SalesSummary> createState() => _SalesSummaryState();
}

class _SalesSummaryState extends State<SalesSummary> {
  String month = businessMonth();
  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    if (!w.isOwner) return const SizedBox.shrink();
    final stats = SalesStats(
      leads: w.list('salesLeads'),
      tasks: w.list('salesTasks'),
      payments: w.list('salesPayments'),
      month: month,
      employeeId: w.isOwner ? null : w.uid,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              w.isOwner ? 'Team sales performance' : 'My sales performance',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            monthControl(
              context,
              month,
              (value) => setState(() => month = value),
            ),
            if (widget.onOpen != null)
              TextButton.icon(
                onPressed: widget.onOpen,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Open sales workspace'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          minWidth: 220,
          maxColumns: 4,
          children: [
            salesMetric(
              context,
              'Closed sales',
              '${stats.wins}',
              'Won during $month',
            ),
            salesMetric(
              context,
              'Won deal value',
              money(stats.wonValue),
              'Recorded sales, separate from payments',
            ),
            salesMetric(
              context,
              'Open pipeline',
              '${stats.open}',
              money(stats.pipelineValue),
            ),
            salesMetric(
              context,
              'Overdue follow-ups',
              '${stats.overdueTasks + stats.overdueLeads}',
              'Tasks and lead follow-up dates',
            ),
            if (w.isOwner)
              salesMetric(
                context,
                'Recorded collections',
                money(stats.collected),
                'Owner-recorded payments during $month',
              ),
            salesMetric(
              context,
              'Conversion',
              '${(stats.conversion * 100).toStringAsFixed(0)}%',
              'Won ÷ won and lost deals this month',
            ),
          ],
        ),
        const SizedBox(height: 16),
        EmployeePerformance(w, month),
      ],
    );
  }
}

class EmployeePerformance extends StatelessWidget {
  const EmployeePerformance(this.workspace, this.month, {super.key});
  final Workspace workspace;
  final String month;
  @override
  Widget build(BuildContext context) {
    final service = SalesService(workspace);
    final people = workspace.isOwner
        ? service.people
        : {workspace.uid: service.people[workspace.uid] ?? 'My progress'};
    return ResponsiveGrid(
      minWidth: 290,
      maxColumns: 3,
      children: [
        for (final entry in people.entries)
          panel(
            Builder(
              builder: (context) {
                final stats = SalesStats(
                  leads: workspace.list('salesLeads'),
                  tasks: workspace.list('salesTasks'),
                  payments: workspace.list('salesPayments'),
                  month: month,
                  employeeId: entry.key,
                );
                final target = workspace.get(
                  'salesTargets/${entry.key}_$month',
                );
                final count = minorAmount(target, 'wins'),
                    value = minorAmount(target, 'amountMinor');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.value,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${stats.wins} sales closed · ${money(stats.wonValue)}',
                    ),
                    const SizedBox(height: 8),
                    if (count > 0) ...[
                      LinearProgressIndicator(
                        value: (stats.wins / count).clamp(0, 1),
                      ),
                      const SizedBox(height: 6),
                      Text('${stats.wins} of $count sales target'),
                    ] else
                      const Text('No sales count target set'),
                    if (value > 0) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: (stats.wonValue / value).clamp(0, 1),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${money(stats.wonValue)} of ${money(value)} target',
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      '${stats.open} open leads · ${stats.completedTasks} completed follow-ups',
                    ),
                    Text(
                      '${stats.overdueTasks + stats.overdueLeads} overdue · ${(stats.conversion * 100).toStringAsFixed(0)}% conversion',
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class SalesWorkspace extends StatefulWidget {
  const SalesWorkspace(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<SalesWorkspace> createState() => _SalesWorkspaceState();
}

class _SalesWorkspaceState extends State<SalesWorkspace> {
  Workspace get w => widget.workspace;
  SalesService get service => SalesService(w);
  String search = '', stage = 'All', section = 'Pipeline', taskFilter = 'Open';
  bool board = true;

  Future<void> editLead([Record? row]) async {
    final editor = service;
    final people = service.assignees;
    if (row != null && !people.containsKey(label(row['assignedTo']))) {
      people[label(row['assignedTo'])] =
          service.people[label(row['assignedTo'])] ?? label(row['assignedTo']);
    }
    final clients = {
      '': 'Not linked',
      for (final c in w.list('clients'))
        label(c['id']): '${c['name']} · ${c['id']}',
    };
    final result = await editFields(
      context,
      row == null ? 'New sales lead' : 'Edit sales lead',
      [
        const Field('title', 'Opportunity', limit: 200),
        const Field('contactName', 'Contact name', limit: 200),
        const Field(
          'email',
          'Contact email',
          optional: true,
          email: true,
          limit: 254,
        ),
        const Field('phone', 'Phone', optional: true, limit: 40),
        Field(
          'assignedTo',
          'Assigned employee',
          options: people.keys.toList(),
          optionLabels: people,
        ),
        Field(
          'clientId',
          'Linked client',
          optional: true,
          options: clients.keys.toList(),
          optionLabels: clients,
        ),
        const Field('value', 'Deal value (INR)', min: 0, max: 1000000000),
        const Field(
          'source',
          'Lead source',
          options: [
            'Referral',
            'Website',
            'Gym',
            'Campaign',
            'Walk-in',
            'Other',
          ],
        ),
        const Field(
          'nextFollowUp',
          'Next follow-up (YYYY-MM-DD)',
          optional: true,
          date: true,
        ),
        const Field('notes', 'Notes', optional: true, lines: 3, limit: 2000),
      ],
      {
        ...?row,
        'assignedTo': row?['assignedTo'] ?? w.uid,
        'value': moneyInput(minorAmount(row ?? {}, 'valueMinor')),
        'source': row?['source'] ?? 'Other',
        'clientId': row?['clientId'] ?? '',
        'nextFollowUp': row?['nextFollowUp'] ?? businessDate(),
      },
    );
    if (result == null || !mounted) return;
    await salesAction(context, () => editor.saveLead(result, row));
  }

  Future<void> changeStage(Record row, String next) async {
    final editor = service;
    if (next == row['stage']) return;
    String reason = '';
    if (next == 'Lost') {
      final result = await editFields(
        context,
        'Record lost opportunity',
        const [Field('reason', 'Reason', lines: 3, limit: 1000)],
        {},
      );
      if (result == null || !mounted) return;
      reason = label(result['reason']);
    } else if (next == 'Won') {
      final values = await editFields(
        context,
        'Record closed sale',
        [
          Field(
            'closer',
            'Sale closed by',
            options: service.assignees.keys.toList(),
            optionLabels: service.assignees,
          ),
        ],
        {'closer': row['assignedTo']},
      );
      if (values == null || !mounted) return;
      await salesAction(
        context,
        () => editor.moveStage(row, next, closerUid: label(values['closer'])),
      );
      return;
    }
    await salesAction(
      context,
      () => editor.moveStage(row, next, reason: reason),
    );
  }

  Future<void> editTask([Record? row]) async {
    final editor = service;
    final people = service.assignees;
    if (row != null && !people.containsKey(label(row['assignedTo']))) {
      people[label(row['assignedTo'])] =
          service.people[label(row['assignedTo'])] ?? label(row['assignedTo']);
    }
    final leads = {
      '': 'General follow-up',
      for (final l in w.list('salesLeads')) label(l['id']): label(l['title']),
    };
    final result = await editFields(
      context,
      row == null ? 'New follow-up' : 'Edit follow-up',
      [
        const Field('title', 'Task', limit: 200),
        Field(
          'assignedTo',
          'Assigned employee',
          options: people.keys.toList(),
          optionLabels: people,
        ),
        Field(
          'leadId',
          'Related opportunity',
          optional: true,
          options: leads.keys.toList(),
          optionLabels: leads,
        ),
        const Field('dueOn', 'Due date (YYYY-MM-DD)', date: true),
        const Field('priority', 'Priority', options: ['Low', 'Normal', 'High']),
      ],
      {
        ...?row,
        'assignedTo': row?['assignedTo'] ?? w.uid,
        'leadId': row?['leadId'] ?? '',
        'dueOn': row?['dueOn'] ?? businessDate(),
        'priority': row?['priority'] ?? 'Normal',
      },
    );
    if (result == null || !mounted) return;
    await salesAction(context, () => editor.saveTask(result, row));
  }

  Future<void> payment(Record row) async {
    final editor = service;
    final values = await editFields(
      context,
      'Record received payment',
      const [
        Field('amount', 'Amount received (INR)', min: .01, max: 1000000000),
        Field('paidOn', 'Payment date (YYYY-MM-DD)', date: true),
        Field('reference', 'Receipt or payment reference', limit: 200),
      ],
      {'paidOn': businessDate()},
    );
    if (values == null || !mounted) return;
    await salesAction(context, () => editor.recordPayment(row, values));
  }

  Future<void> archive(Record row) async {
    final editor = service;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Archive opportunity?'),
        content: const Text(
          'This removes the opportunity and its linked follow-up tasks from active views. Won sales remain in reporting.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await salesAction(context, () => editor.archiveLead(row));
    }
  }

  void details(String id) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Opportunity details'),
      content: SizedBox(
        width: 650,
        child: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: w,
            builder: (context, _) {
              final row = w.get('salesLeads/$id');
              if (row.isEmpty) {
                return const Text(
                  'This opportunity is no longer available to your account.',
                );
              }
              final events = recent(w, 'activity').where(
                (event) =>
                    record(event['details'])['recordId'] == id ||
                    record(event['details'])['leadId'] == id,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label(row['title']),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${row['contactName']} · ${row['email']} · ${row['phone']}',
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Assigned to ${service.people[row['assignedTo']] ?? row['assignedTo']}',
                  ),
                  Text(
                    '${row['stage']} · ${money(minorAmount(row, 'valueMinor'))}',
                  ),
                  if (label(row['nextFollowUp']).isNotEmpty)
                    Text('Follow-up: ${row['nextFollowUp']}'),
                  if (label(row['closedBy']).isNotEmpty)
                    Text(
                      'Closed by ${service.people[row['closedBy']] ?? row['closedBy']} on ${row['closedOn']} (owner recorded)',
                    ),
                  if (label(row['lostReason']).isNotEmpty)
                    Text('Lost reason: ${row['lostReason']}'),
                  if (label(row['notes']).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(label(row['notes'])),
                    ),
                  if (row['stage'] == 'Won') ...[
                    const Divider(),
                    Text(
                      'Owner-recorded received: ${money(minorAmount(row, 'receivedMinor'))}',
                    ),
                    Text(
                      'Outstanding: ${money(minorAmount(row, 'valueMinor') - minorAmount(row, 'receivedMinor'))}',
                    ),
                    const Text(
                      'Recorded collections are entered by the owner. They are not automatic payment-provider verification.',
                    ),
                    if (w.isOwner &&
                        minorAmount(row, 'receivedMinor') <
                            minorAmount(row, 'valueMinor'))
                      TextButton.icon(
                        onPressed: () => payment(row),
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('Record payment'),
                      ),
                  ],
                  const Divider(),
                  const Text(
                    'Change history',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (events.isEmpty) const Text('No changes recorded yet.'),
                  for (final event in events)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(label(event['action'])),
                      subtitle: Text(
                        '${dateLabel(event['at'])}\n${service.people[event['actorId']] ?? event['actorId']}',
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Close'),
        ),
      ],
    ),
  );
  Widget leadCard(Record row) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => details(label(row['id'])),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label(row['title']),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(label(row['contactName'])),
                const SizedBox(height: 6),
                Text(money(minorAmount(row, 'valueMinor'))),
                Text(
                  service.people[row['assignedTo']] ?? label(row['assignedTo']),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (label(row['nextFollowUp']).isNotEmpty &&
                    openStages.contains(row['stage']))
                  Text(
                    'Follow-up ${row['nextFollowUp']}',
                    style: TextStyle(
                      color:
                          label(row['nextFollowUp']).compareTo(businessDate()) <
                              0
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                  ),
                if (row['stage'] == 'Won')
                  Text(
                    'Closed ${row['closedOn']} · ${service.people[row['closedBy']] ?? row['closedBy']}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusPill(label(row['stage'])),
            if (row['stage'] != 'Won') ...[
              IconButton(
                tooltip: 'Edit opportunity',
                onPressed: () => editLead(row),
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              PopupMenuButton<String>(
                tooltip: 'Change stage',
                onSelected: (value) => changeStage(row, value),
                itemBuilder: (_) => [
                  for (final value in salesStages)
                    if (value != row['stage'])
                      PopupMenuItem(value: value, child: Text(value)),
                ],
                icon: const Icon(Icons.swap_horiz, size: 18),
              ),
              if (w.isOwner)
                IconButton(
                  tooltip: 'Archive opportunity',
                  onPressed: () => archive(row),
                  icon: const Icon(Icons.archive_outlined, size: 18),
                ),
            ],
            TextButton(
              onPressed: () => details(label(row['id'])),
              child: const Text('Details'),
            ),
          ],
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final leads =
        w
            .list('salesLeads')
            .where(
              (r) =>
                  (stage == 'All' || r['stage'] == stage) &&
                  '${r['title']} ${r['contactName']} ${r['email']} ${service.people[r['assignedTo']]}'
                      .toLowerCase()
                      .contains(search.toLowerCase()),
            )
            .toList()
          ..sort(
            (a, b) =>
                label(a['nextFollowUp']).compareTo(label(b['nextFollowUp'])),
          );
    final tasks =
        w
            .list('salesTasks')
            .where(
              (r) =>
                  taskFilter == 'All' ||
                  (taskFilter == 'Overdue'
                      ? overdue(r, businessDate())
                      : r['status'] == taskFilter),
            )
            .toList()
          ..sort((a, b) => label(a['dueOn']).compareTo(label(b['dueOn'])));
    if (!w.isOwner) return const Center(child: Text('Owner access required.'));
    return Screen([
      heading(
        context,
        w.isOwner ? 'Sales workspace' : 'My sales workspace',
        'Track opportunities, follow-ups and the people who close each sale.',
      ),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: editLead,
            icon: const Icon(Icons.add),
            label: const Text('New lead'),
          ),
          OutlinedButton.icon(
            onPressed: editTask,
            icon: const Icon(Icons.task_alt),
            label: const Text('New follow-up'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tab in [
            'Pipeline',
            'Follow-ups',
            'Performance',
            if (w.isOwner) 'Payments',
          ])
            ChoiceChip(
              label: Text(tab),
              selected: section == tab,
              onSelected: (_) => setState(() => section = tab),
            ),
        ],
      ),
      const SizedBox(height: 20),
      if (section == 'Performance') SalesSummary(w),
      if (section == 'Pipeline') ...[
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search opportunities or contacts',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => search = value),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in ['All', ...salesStages])
              ChoiceChip(
                label: Text(value),
                selected: stage == value,
                onSelected: (_) => setState(() => stage = value),
              ),
            FilterChip(
              label: const Text('Board view'),
              selected: board,
              onSelected: (value) => setState(() => board = value),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (leads.isEmpty)
          panel(
            const Text(
              'No matching opportunities. Add a lead to start tracking sales.',
            ),
          ),
        if (!board)
          for (final row in leads) leadCard(row),
        if (board && leads.isNotEmpty)
          ResponsiveGrid(
            minWidth: 290,
            maxColumns: 3,
            children: [
              for (final value in salesStages)
                if (stage == 'All' || value == stage)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          '$value · ${leads.where((r) => r['stage'] == value).length}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      for (final row in leads.where((r) => r['stage'] == value))
                        leadCard(row),
                    ],
                  ),
            ],
          ),
      ],
      if (section == 'Follow-ups') ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in ['Open', 'Overdue', 'Done', 'All'])
              ChoiceChip(
                label: Text(value),
                selected: taskFilter == value,
                onSelected: (_) => setState(() => taskFilter = value),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (tasks.isEmpty) panel(const Text('No follow-ups in this view.')),
        for (final task in tasks)
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  label(task['title']),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${task['dueOn']} · ${task['priority']} · ${service.people[task['assignedTo']] ?? task['assignedTo']}',
                ),
                if (overdue(task, businessDate()))
                  Text(
                    'Overdue',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (label(task['leadId']).isNotEmpty)
                  Text(
                    w
                            .get('salesLeads/${task['leadId']}')['title']
                            ?.toString() ??
                        'Linked opportunity unavailable',
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () => salesAction(
                        context,
                        () => service.completeTask(task),
                      ),
                      icon: Icon(
                        task['status'] == 'Done' ? Icons.undo : Icons.check,
                      ),
                      label: Text(
                        task['status'] == 'Done' ? 'Reopen' : 'Complete',
                      ),
                    ),
                    TextButton(
                      onPressed: () => editTask(task),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
      if (section == 'Payments' && w.isOwner) ...[
        panel(
          const Text(
            'Received payments recorded by the owner. Closed deal values and received funds are reported separately. Open a won sale to record a payment. Voiding a payment preserves its history.',
          ),
        ),
        if (w.list('salesPayments').isEmpty)
          panel(const Text('No payments recorded.')),
        for (final row in w.list('salesPayments'))
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${money(minorAmount(row, 'amountMinor'))} · ${row['status']}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('${row['paidOn']} · ${row['reference']}'),
                Text(label(w.get('salesLeads/${row['leadId']}')['title'])),
                if (row['status'] == 'Recorded')
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () async {
                        final yes = await showDialog<bool>(
                          context: context,
                          builder: (dialog) => AlertDialog(
                            title: const Text('Void this payment?'),
                            content: const Text(
                              'The payment stays in history and is removed from received totals.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialog, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(dialog, true),
                                child: const Text('Void payment'),
                              ),
                            ],
                          ),
                        );
                        if (yes == true && context.mounted) {
                          await salesAction(
                            context,
                            () => service.voidPayment(row),
                          );
                        }
                      },
                      child: const Text('Void payment'),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ]);
  }
}

class EmployeePortal extends StatefulWidget {
  const EmployeePortal(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<EmployeePortal> createState() => _EmployeePortalState();
}

class _EmployeePortalState extends State<EmployeePortal> {
  Workspace get w => widget.workspace;
  SalesService get service => SalesService(w);
  String month = businessMonth(), search = '';
  Future<void> editEmployee([Record? employee]) async {
    final editor = service;
    final accounts = service.assignees;
    final id = label(
      employee?['id'] ??
          accounts.keys.where((key) => key != w.workspaceId).firstOrNull ??
          w.workspaceId,
    );
    final values = await editFields(
      context,
      'Employee profile',
      [
        Field(
          'accountId',
          'Team account',
          options: employee == null ? accounts.keys.toList() : [id],
          optionLabels: service.people,
        ),
        const Field('name', 'Employee name', limit: 120),
        const Field('jobTitle', 'Job title', limit: 120),
        const Field(
          'email',
          'Work email',
          optional: true,
          email: true,
          limit: 254,
        ),
        const Field('phone', 'Phone', optional: true, limit: 40),
        const Field('manager', 'Reporting manager', optional: true, limit: 120),
        const Field('startOn', 'Start date (YYYY-MM-DD)', date: true),
        const Field(
          'status',
          'Employment status',
          options: ['Active', 'On leave'],
        ),
      ],
      {
        ...?employee,
        'accountId': id,
        'name': employee?['name'] ?? '',
        'jobTitle':
            employee?['jobTitle'] ??
            (id == w.workspaceId ? 'Practice owner' : 'Sales associate'),
        'startOn': employee?['startOn'] ?? businessDate(),
        'status': employee?['status'] ?? 'Active',
      },
    );
    if (values == null || !mounted) return;
    await salesAction(context, () => editor.saveEmployee(values));
  }

  Future<void> assignClients(Record employee) async {
    final editor = service;
    final selected = (employee['clientIds'] as List? ?? []).map(label).toSet();
    final clients = w.list('clients');
    String query = '';
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('Assign clients to ${employee['name']}'),
          content: SizedBox(
            width: 500,
            height: 420,
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search client name or ID',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => update(() => query = v.toLowerCase()),
                ),
                const SizedBox(height: 12),
                Text('${selected.length} clients selected'),
                Expanded(
                  child: ListView(
                    children: [
                      for (final client in clients)
                        if ('${client['name']} ${client['id']}'
                            .toLowerCase()
                            .contains(query))
                          CheckboxListTile(
                            title: Text(label(client['name'])),
                            subtitle: Text(label(client['id'])),
                            value: selected.contains(client['id']),
                            onChanged: (value) => update(() {
                              if (value == true) {
                                selected.add(label(client['id']));
                              } else {
                                selected.remove(client['id']);
                              }
                            }),
                          ),
                      if (clients.isEmpty)
                        const Text('Add clients before assigning them.'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, selected.toList()),
              child: const Text('Save assignments'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    await salesAction(context, () => editor.assignClients(employee, result));
  }

  Future<void> editTarget(String uid) async {
    final editor = service;
    final target = w.get('salesTargets/${uid}_$month');
    final values = await editFields(
      context,
      'Monthly target · ${service.people[uid] ?? uid}',
      const [
        Field('month', 'Reporting month (YYYY-MM)', month: true),
        Field('wins', 'Sales to close', min: 0, max: 10000, whole: true),
        Field('amount', 'Won deal value target (INR)', min: 0, max: 1000000000),
      ],
      {
        'month': month,
        'wins': target['wins'] ?? 0,
        'amount': moneyInput(minorAmount(target, 'amountMinor')),
      },
    );
    if (values == null || !mounted) return;
    await salesAction(
      context,
      () => editor.saveTarget({...values, 'assignedTo': uid}),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!w.isOwner) return const Center(child: Text('Owner access required.'));
    final people = w.isOwner
        ? service.people
        : {w.uid: service.people[w.uid] ?? 'My profile'};
    final matches = people.entries.where(
      (e) => '${e.value} ${e.key}'.toLowerCase().contains(search.toLowerCase()),
    );
    return Screen([
      heading(
        context,
        w.isOwner ? 'Employee management' : 'My employee portal',
        w.isOwner
            ? 'Employee profiles, reporting managers, monthly targets and individual progress.'
            : 'Your profile, targets, sales and follow-up progress.',
      ),
      if (w.isOwner) ...[
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: editEmployee,
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Employee profile'),
            ),
            const Text('Grant or revoke sign-in access in Team access.'),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search employee name or account ID',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => search = v),
        ),
      ],
      monthControl(context, month, (value) => setState(() => month = value)),
      EmployeePerformance(w, month),
      const SizedBox(height: 20),
      for (final entry in matches)
        panel(
          Builder(
            builder: (context) {
              final employee = w.get('employees/${entry.key}');
              final active =
                  entry.key == w.workspaceId ||
                  w.get('members/${entry.key}')['active'] == true;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    entry.value,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (w.isOwner)
                    Text(
                      active
                          ? 'Workspace access active'
                          : 'Workspace access revoked',
                    ),
                  if (employee.isEmpty)
                    const Text('Employee profile not completed.')
                  else ...[
                    Text('${employee['jobTitle']} · ${employee['status']}'),
                    if (label(employee['manager']).isNotEmpty)
                      Text('Reports to ${employee['manager']}'),
                    Text('Joined ${employee['startOn']}'),
                    if (label(employee['email']).isNotEmpty)
                      SelectableText(label(employee['email'])),
                    if (label(employee['phone']).isNotEmpty)
                      SelectableText(label(employee['phone'])),
                  ],
                  if (w.isOwner && active)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () => editEmployee(
                            employee.isEmpty
                                ? {'id': entry.key, 'name': entry.value}
                                : employee,
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit profile'),
                        ),
                        if (employee.isNotEmpty)
                          TextButton.icon(
                            onPressed: () => assignClients(employee),
                            icon: const Icon(
                              Icons.person_pin_outlined,
                              size: 18,
                            ),
                            label: const Text('Assign clients'),
                          ),
                        TextButton.icon(
                          onPressed: () => editTarget(entry.key),
                          icon: const Icon(Icons.flag_outlined, size: 18),
                          label: const Text('Set monthly target'),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Assigned clients: ${(employee['clientIds'] as List? ?? []).length}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  for (final clientId in employee['clientIds'] as List? ?? [])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        label(w.get('clients/$clientId')['name']).isEmpty
                            ? 'Client unavailable'
                            : label(w.get('clients/$clientId')['name']),
                      ),
                      subtitle: Text(label(clientId)),
                    ),
                  const Text(
                    'Recent closed sales',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  for (final lead
                      in w
                          .list('salesLeads')
                          .where(
                            (r) =>
                                r['stage'] == 'Won' &&
                                r['closedBy'] == entry.key &&
                                label(r['closedOn']).startsWith(month),
                          ))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(label(lead['title'])),
                      subtitle: Text(
                        '${lead['closedOn']} · ${money(minorAmount(lead, 'valueMinor'))}',
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      const SizedBox(height: 20),
      const Text(
        'Recent activity',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      for (final event
          in recent(w, 'activity')
              .where(
                (e) => const [
                  'Sales',
                  'Sales task',
                  'Employee',
                  'Employee target',
                  'Sales payment',
                ].contains(e['entity']),
              )
              .take(25))
        ListTile(
          title: Text('${event['action']} · ${event['label']}'),
          subtitle: Text(
            '${dateLabel(event['at'])} · ${service.people[event['actorId']] ?? event['actorId']}',
          ),
        ),
    ]);
  }
}

class OwnerActivitySummary extends StatefulWidget {
  const OwnerActivitySummary(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<OwnerActivitySummary> createState() => _OwnerActivitySummaryState();
}

class _OwnerActivitySummaryState extends State<OwnerActivitySummary> {
  String month = businessMonth();
  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    if (!w.isOwner) return const SizedBox.shrink();
    final people = SalesService(w).people;
    final events = w.list('activity');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Team work tracking',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            monthControl(
              context,
              month,
              (value) => setState(() => month = value),
            ),
          ],
        ),
        const Text(
          'Activity from the existing client, questionnaire, diet-plan and progress workflows.',
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          minWidth: 290,
          maxColumns: 3,
          children: [
            for (final person in people.entries)
              panel(
                Builder(
                  builder: (context) {
                    final stats = ClinicalActivityStats(
                      events,
                      person.key,
                      month,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.value,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${stats.clientCreates} clients added · ${stats.clientUpdates} client edits',
                        ),
                        Text('${stats.questionnaires} questionnaire saves'),
                        Text('${stats.publishedPlans} plans published'),
                        Text('${stats.checkins} progress updates'),
                        const SizedBox(height: 8),
                        Text(
                          stats.lastAt == null
                              ? 'No activity this month'
                              : 'Last saved ${dateLabel(stats.lastAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}
