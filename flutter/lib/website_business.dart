import 'billing_api.dart';
import 'credits.dart';
import 'generator_monitor.dart';

import 'package:flutter/material.dart';

import 'workspace.dart';
import 'design.dart';
import 'screens.dart';
import 'forms.dart';
import 'sales.dart' show salesAction;
import 'sales_data.dart';
import 'sales_metrics.dart';
import 'business_data.dart';
import 'invoice_tools.dart' show showInvoice;
import 'team.dart' show TeamAccess;

String grouped(num n) {
  final raw = n.abs().round().toString();
  if (raw.length <= 3) return '${n < 0 ? '-' : ''}$raw';
  final tail = raw.substring(raw.length - 3),
      head = raw.substring(0, raw.length - 3);
  final chunks = <String>[];
  for (int end = head.length; end > 0; end -= 2) {
    chunks.insert(0, head.substring(end - 2 < 0 ? 0 : end - 2, end));
  }
  return '${n < 0 ? '-' : ''}${chunks.join(',')},$tail';
}

String rupees(num n) => '₹${grouped(n)}';
String websiteMoney(int minor) => rupees(minor / 100);
Widget webMetric(
  BuildContext context,
  String title,
  String value,
  String caption,
) {
  final colour = switch (title) {
    'Generated plans' ||
    'Input tokens' ||
    'Booked revenue' ||
    'Close rate' => const Color(0xff79a8d3),
    'Token consumption' ||
    'Output tokens' ||
    'Payments received' ||
    'Open follow-ups' => const Color(0xffe6b359),
    'Client check-ins' ||
    'Check-ins recorded' ||
    'Total tokens' ||
    'Outstanding' ||
    'Active associates' => const Color(0xffa195ca),
    _ => const Color(0xff63b68a),
  };
  return Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 3, color: colour),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              Text(
                int.tryParse(value) != null ? grouped(int.parse(value)) : value,
                style: const TextStyle(
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(caption, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget websiteNotice(BuildContext context, String text) => Container(
  margin: const EdgeInsets.only(bottom: 24),
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: Theme.of(context).colorScheme.surface,
    border: Border.all(color: Theme.of(context).colorScheme.outline),
    borderRadius: BorderRadius.circular(8),
  ),
  child: Text(text, style: Theme.of(context).textTheme.bodySmall),
);
Widget businessNotice(BuildContext context, Workspace w) =>
    w.optionalFailures.isNotEmpty
    ? websiteNotice(
        context,
        'Some team reporting could not be loaded. Publish the updated reporting rules to activate these queries. Your original workspace is available.',
      )
    : const SizedBox.shrink();
Widget section(
  BuildContext context,
  String title,
  Widget content, {
  Widget? action,
}) => panel(
  Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          ?action,
        ],
      ),
      const SizedBox(height: 20),
      content,
    ],
  ),
);
Widget websiteTable(
  List<String> headers,
  List<List<Widget>> rows, {
  String empty = 'No records yet.',
}) => rows.isEmpty
    ? Padding(padding: const EdgeInsets.all(20), child: Text(empty))
    : LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: DataTable(
              headingRowHeight: 44,
              dataRowMinHeight: 62,
              dataRowMaxHeight: double.infinity,
              columnSpacing: 28,
              columns: [
                for (final h in headers)
                  DataColumn(
                    label: Text(
                      h,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .6,
                      ),
                    ),
                  ),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    cells: [
                      for (final cell in row)
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 210),
                            child: cell,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
Widget cell(Object? value) => Text(
  value is num ? grouped(value) : label(value),
  style: const TextStyle(fontSize: 12),
);
Widget filterChoice(
  String title,
  String value,
  Map<String, String> choices,
  ValueChanged<String> changed,
) => LayoutBuilder(
  builder: (context, box) => SizedBox(
    width: box.maxWidth < 600 ? box.maxWidth : 220,
    child: DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: title),
      isExpanded: true,
      items: [
        for (final e in choices.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) changed(v);
      },
    ),
  ),
);

class WebsiteUsage extends StatefulWidget {
  const WebsiteUsage(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<WebsiteUsage> createState() => _WebsiteUsageState();
}

class _WebsiteUsageState extends State<WebsiteUsage> {
  String month = '', associate = '', model = '';
  Workspace get w => widget.workspace;
  @override
  Widget build(BuildContext context) {
    final people = businessPeople(w), events = w.list('usageEvents');
    final usage = Consumption(
      events,
      actor: w.isOwner ? associate : w.uid,
      month: month,
      model: model,
    );
    return Screen([
      heading(
        context,
        'Token consumption',
        w.isOwner
            ? 'Consolidated usage and each generator’s consumption, by model and generated plan.'
            : 'Your generation usage, by model and plan.',
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: () => salesAction(context, w.refreshUsage),
          child: const Text('Refresh usage'),
        ),
      ),
      const SizedBox(height: 20),
      businessNotice(context, w),
      const SizedBox(height: 12),
      Wrap(
        spacing: 16,
        runSpacing: 20,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 600
                ? double.infinity
                : 180,
            child: TextFormField(
              initialValue: month,
              decoration: const InputDecoration(
                labelText: 'Month',
                hintText: 'YYYY-MM · all if blank',
              ),
              onChanged: (v) {
                if (v.isEmpty || validBusinessMonth(v)) {
                  setState(() => month = v);
                }
              },
            ),
          ),
          if (w.isOwner)
            filterChoice('Generator', associate, {
              '': 'Everyone',
              ...people,
            }, (v) => setState(() => associate = v)),
          filterChoice('Model tier', model, {
            '': 'All models',
            for (final t in subscriptionPlans.keys) t: t,
          }, (v) => setState(() => model = v)),
        ],
      ),
      const SizedBox(height: 24),
      ResponsiveGrid(
        minWidth: 170,
        children: [
          webMetric(
            context,
            'Generation requests',
            '${usage.records.length}',
            '',
          ),
          webMetric(
            context,
            'Input tokens',
            '${usage.input}',
            'Includes cached input',
          ),
          webMetric(context, 'Output tokens', '${usage.output}', ''),
          webMetric(
            context,
            'Total tokens',
            '${usage.total}',
            '${usage.credits} generation credits',
          ),
        ],
      ),
      section(
        context,
        'Usage by model',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            websiteTable(
              [
                'MODEL',
                'REQUESTS',
                'INPUT',
                'OUTPUT',
                'TOTAL TOKENS',
                'CREDITS',
              ],
              [
                for (final tier in subscriptionPlans.keys)
                  _modelRow(tier, Consumption(usage.records, model: tier)),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Tokens measure model input and output. Credits are a separate subscription unit. Failed attempts may still consume provider tokens. Draft edits and copied plans do not imply generation usage.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      if (w.isOwner)
        section(
          context,
          'Usage by team member',
          websiteTable(
            ['TEAM MEMBER', 'REQUESTS', 'TOTAL TOKENS', 'CREDITS'],
            [
              for (final e in people.entries)
                _personRow(e.value, Consumption(usage.records, actor: e.key)),
            ],
          ),
        ),
      section(
        context,
        'Generation ledger',
        websiteTable(
          [
            'DATE',
            'PLAN / REQUEST',
            'GENERATOR',
            'MODEL',
            'INPUT',
            'CACHED INPUT',
            'OUTPUT',
            'TOTAL',
            'CREDITS',
            'RESULT',
          ],
          [
            for (final e in usage.records.reversed)
              [
                cell(label(e['at']).split('T').first),
                cell(
                  w.get('plans/${e['planId']}')['name'] ??
                      e['planId'] ??
                      'No plan produced',
                ),
                cell(people[e['actorId']] ?? e['actorId']),
                cell('${e['model']}\n${e['providerModel']}'),
                cell(e['inputTokens']),
                cell(e['cachedInputTokens']),
                cell(e['outputTokens']),
                cell(
                  (e['inputTokens'] as num? ?? 0) +
                      (e['outputTokens'] as num? ?? 0),
                ),
                cell(e['credits']),
                StatusPill(label(e['status'])),
              ],
          ],
          empty: 'No provider usage has been reported yet. Actual consumption appears after the model integration reports it.',
        ),
      ),
      section(
        context,
        'Planning your subscription',
        const Text(
          'Filter to a complete month and compare generation credits by model with your subscription capacity. Token counts alone do not determine the subscription price.',
        ),
      ),
    ]);
  }

  List<Widget> _modelRow(String tier, Consumption u) => [
    cell(tier),
    cell(u.records.length),
    cell(u.input),
    cell(u.output),
    cell(u.total),
    cell(u.credits),
  ];
  List<Widget> _personRow(String name, Consumption u) => [
    cell(name),
    cell(u.records.length),
    cell(u.total),
    cell(u.credits),
  ];
}

class WebsiteSubscription extends StatelessWidget {
  const WebsiteSubscription(this.workspace, {super.key});
  final Workspace workspace;
  @override
  Widget build(BuildContext context) {
    final current = workspace.get('entitlements/current');
    return Screen([
      heading(
        context,
        'Subscription & credits',
        'Choose the capacity that fits your practice.',
      ),
      businessNotice(context, workspace),
      section(
        context,
        label(current['tier']).isEmpty
            ? 'No active subscription'
            : label(current['tier']),
        Text('${current['credits'] ?? 0} credits available'),
      ),
      ResponsiveGrid(
        minWidth: 240,
        maxColumns: 3,
        children: [
          for (final entry in subscriptionPlans.entries)
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    entry.key,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  Text('${entry.value.credits} credits per month'),
                  const SizedBox(height: 18),
                  Text(
                    rupees(entry.value.price),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Text('Monthly price'),
                  const SizedBox(height: 14),
                  const Text('One credit per completed output.'),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: workspace.isOwner
                        ? () => reviewBillingCheckout(
                            context,
                            workspace,
                            tier: entry.key,
                          )
                        : null,
                    child: Text('Choose ${entry.key}'),
                  ),
                ],
              ),
            ),
        ],
      ),
      if (!BillingApi.configured)
        const Text(
          'Purchases are not available yet. Your existing subscription and credit balance remain available.',
        ),
      section(
        context,
        'Credit top-up',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('1 credit = 1 completed diet plan output.'),
            const SizedBox(height: 16),
            CreditPackPicker(workspace),
          ],
        ),
      ),
    ]);
  }
}

class WebsiteBilling extends StatelessWidget {
  const WebsiteBilling(this.workspace, {super.key});
  final Workspace workspace;
  Future<void> invoice(BuildContext context, Record i) =>
      showInvoice(context, i);

  @override
  Widget build(BuildContext context) => Screen([
    heading(context, 'Billing', 'Subscription invoices and payment history.'),
    businessNotice(context, workspace),
    section(
      context,
      'Invoice history',
      websiteTable(
        ['INVOICE', 'DATE', 'DESCRIPTION', 'AMOUNT', 'STATUS', 'ACTION'],
        [
          for (final i in workspace.list('invoices'))
            [
              cell('${i['id']}'),
              cell(i['date']),
              cell(i['description']),
              cell(rupees(i['amount'] as num? ?? 0)),
              StatusPill(label(i['status'])),
              OutlinedButton(
                onPressed: () => invoice(context, i),
                child: const Text('View invoice'),
              ),
            ],
        ],
        empty: 'No confirmed invoices yet.',
      ),
    ),
  ]);
}

class WebsiteSales extends StatefulWidget {
  const WebsiteSales(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<WebsiteSales> createState() => _WebsiteSalesState();
}

class _WebsiteSalesState extends State<WebsiteSales> {
  Workspace get w => widget.workspace;
  String month = '', associate = '';
  Future<void> edit([Record? old]) async {
    final people = SalesService(w).assignees;
    final values = await editFields(
      context,
      old == null ? 'New opportunity' : 'Update opportunity',
      [
        const Field('title', 'Opportunity', limit: 200),
        const Field('contactName', 'Contact name', limit: 200),
        const Field('email', 'Email', email: true, optional: true, limit: 254),
        const Field('phone', 'Phone', optional: true, limit: 40),
        Field(
          'assignedTo',
          'Assigned associate',
          options: people.keys.toList(),
          optionLabels: people,
        ),
        const Field('value', 'Deal value (INR)', min: 0, max: 1000000000),
        const Field(
          'source',
          'Source',
          options: [
            'Referral',
            'Website',
            'Gym',
            'Campaign',
            'Walk-in',
            'Other',
          ],
        ),
        if (old != null) const Field('stage', 'Stage', options: salesStages),
        const Field(
          'nextFollowUp',
          'Next follow-up',
          date: true,
          optional: true,
        ),
        const Field('notes', 'Notes', optional: true, limit: 2000),
        const Field(
          'lostReason',
          'Reason if lost',
          optional: true,
          limit: 1000,
        ),
      ],
      {
        ...?(old),
        'source': old?['source'] ?? 'Referral',
        'stage': old?['stage'] ?? 'New',
        'assignedTo': old?['assignedTo'] ?? people.keys.firstOrNull ?? '',
        'value': (old?['valueMinor'] as num? ?? 0) / 100,
      },
    );
    if (values == null || !mounted) return;
    await salesAction(context, () async {
      if (!w.isOwner) throw StateError('Only the owner can manage sales.');
      final stage = label(values['stage']).isEmpty
          ? 'New'
          : label(values['stage']);
      if (stage == 'Lost' && label(values['lostReason']).trim().isEmpty) {
        throw StateError('Add a reason for the lost deal.');
      }
      final amount = parseMoney(values['value']);
      if (amount == null) throw StateError('Enter a valid amount.');
      final closed = ['Won', 'Lost'].contains(stage),
          id = label(old?['id'] ?? newId('LEAD'));
      final row = <String, dynamic>{
        'id': id,
        'title': values['title'],
        'contactName': values['contactName'],
        'email': values['email'] ?? '',
        'phone': values['phone'] ?? '',
        'assignedTo': values['assignedTo'],
        'valueMinor': amount,
        'source': values['source'],
        'stage': stage,
        'clientId': old?['clientId'] ?? '',
        'currency': 'INR',
        'nextFollowUp': values['nextFollowUp'] ?? '',
        'notes': values['notes'] ?? '',
        'lostReason': values['lostReason'] ?? '',
        'closedBy': closed
            ? (old?['stage'] == stage ? old!['closedBy'] : values['assignedTo'])
            : '',
        'closedOn': closed
            ? (old?['stage'] == stage ? old!['closedOn'] : businessDate())
            : '',
        'receivedMinor': old?['receivedMinor'] ?? 0,
        'lastPaymentId': old?['lastPaymentId'] ?? '',
      };
      await w.action(
        {'salesLeads/$id': row},
        w.revisions(),
        action: old == null ? 'Created' : 'Updated',
        entity: 'Sales opportunity',
        title: label(values['title']),
      );
    });
  }

  Future<void> receipt(Record lead) async {
    final values = await editFields(
      context,
      'Record a received payment',
      [
        Field(
          'amount',
          'Amount received (INR)',
          min: .01,
          max:
              (minorAmount(lead, 'valueMinor') -
                  minorAmount(lead, 'receivedMinor')) /
              100,
        ),
        const Field('paidOn', 'Payment date', date: true),
        const Field('reference', 'Receipt / reference', limit: 200),
      ],
      {'paidOn': businessDate()},
    );
    if (values != null && mounted) {
      await salesAction(
        context,
        () => SalesService(w).recordPayment(lead, values),
      );
    }
  }

  Future<void> task() async {
    final people = SalesService(w).assignees;
    final values = await editFields(
      context,
      'Add follow-up',
      [
        const Field('title', 'Follow-up task', limit: 200),
        Field(
          'assignedTo',
          'Generator',
          options: people.keys.toList(),
          optionLabels: people,
        ),
        const Field('dueOn', 'Due date', date: true),
        const Field('priority', 'Priority', options: ['Normal', 'High', 'Low']),
      ],
      {
        'assignedTo': people.keys.firstOrNull ?? '',
        'dueOn': businessDate(),
        'priority': 'Normal',
        'leadId': '',
      },
    );
    if (values != null && mounted) {
      await salesAction(context, () => SalesService(w).saveTask(values));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!w.isOwner) return const Center(child: Text('Owner access required.'));
    final people = businessPeople(w),
        leads = w.list('salesLeads'),
        tasks = w.list('salesTasks'),
        payments = w.list('salesPayments');
    final selected = leads
        .where((l) => associate.isEmpty || l['assignedTo'] == associate)
        .toList();
    final stats = SalesStats(
      leads: leads,
      tasks: tasks,
      payments: payments,
      month: month,
      employeeId: associate.isEmpty ? null : associate,
    );
    final won = selected.where(
      (l) => l['stage'] == 'Won' && label(l['closedOn']).startsWith(month),
    );
    final outstanding = won.fold<int>(
      0,
      (s, l) =>
          s + minorAmount(l, 'valueMinor') - minorAmount(l, 'receivedMinor'),
    );
    final openTasks = tasks
        .where(
          (t) =>
              t['status'] == 'Open' &&
              (associate.isEmpty || t['assignedTo'] == associate),
        )
        .length;
    return Screen([
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 18,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          heading(
            context,
            'Sales & team performance',
            'Monitor opportunities, closed deals, collections and follow-ups across your team.',
          ),
          FilledButton(onPressed: edit, child: const Text('Add opportunity')),
        ],
      ),
      businessNotice(context, w),
      Wrap(
        spacing: 16,
        runSpacing: 20,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 600
                ? double.infinity
                : 200,
            child: TextFormField(
              decoration: const InputDecoration(
                labelText: 'Month',
                hintText: 'YYYY-MM · all if blank',
              ),
              onChanged: (v) {
                if (v.isEmpty || validBusinessMonth(v)) {
                  setState(() => month = v);
                }
              },
            ),
          ),
          filterChoice('Generator', associate, {
            '': 'Everyone',
            ...people,
          }, (v) => setState(() => associate = v)),
        ],
      ),
      const SizedBox(height: 24),
      ResponsiveGrid(
        minWidth: 170,
        children: [
          webMetric(
            context,
            'Closed deals',
            '${stats.wins}',
            'Won in the selected period',
          ),
          webMetric(
            context,
            'Booked revenue',
            websiteMoney(stats.wonValue),
            'Closed deal value',
          ),
          webMetric(
            context,
            'Payments received',
            websiteMoney(stats.collected),
            'Recorded receipts in this period',
          ),
          webMetric(
            context,
            'Outstanding',
            websiteMoney(outstanding),
            'Balance on closed deals',
          ),
        ],
      ),
      ResponsiveGrid(
        minWidth: 170,
        children: [
          webMetric(
            context,
            'Open opportunities',
            '${stats.open}',
            '${websiteMoney(stats.pipelineValue)} pipeline value',
          ),
          webMetric(
            context,
            'Close rate',
            '${(stats.conversion * 100).round()}%',
            'Won / (won + lost)',
          ),
          webMetric(context, 'Open follow-ups', '$openTasks', ''),
          webMetric(
            context,
            'Active associates',
            '${w.list('members').where((m) => m['active'] == true).length}',
            '',
          ),
        ],
      ),
      section(
        context,
        'Generator performance',
        websiteTable(
          [
            'GENERATOR',
            'OPEN DEALS',
            'CLOSED DEALS',
            'BOOKED',
            'RECEIVED',
            'OPEN TASKS',
          ],
          [
            for (final p in people.entries)
              if (associate.isEmpty || associate == p.key)
                _person(p, leads, tasks, payments),
          ],
        ),
      ),
      section(
        context,
        'Opportunity pipeline',
        websiteTable(
          [
            'OPPORTUNITY',
            'GENERATOR',
            'STAGE',
            'VALUE',
            'RECEIVED',
            'NEXT FOLLOW-UP',
            'ACTIONS',
          ],
          [
            for (final l in selected)
              [
                cell('${l['title']}\n${l['contactName']} · ${l['source']}'),
                cell(people[l['assignedTo']] ?? l['assignedTo']),
                StatusPill(label(l['stage'])),
                cell(websiteMoney(minorAmount(l, 'valueMinor'))),
                cell(websiteMoney(minorAmount(l, 'receivedMinor'))),
                cell(
                  label(l['nextFollowUp']).isEmpty ? '—' : l['nextFollowUp'],
                ),
                OutlinedButton(
                  onPressed: l['stage'] == 'Won'
                      ? () => receipt(l)
                      : () => edit(l),
                  child: Text(
                    l['stage'] == 'Won' ? 'Record payment' : 'Update deal',
                  ),
                ),
              ],
          ],
        ),
      ),
      section(
        context,
        'Team follow-ups',
        websiteTable(
          ['TASK', 'GENERATOR', 'DUE', 'PRIORITY', 'STATUS', 'ACTION'],
          [
            for (final t in tasks)
              if (associate.isEmpty || t['assignedTo'] == associate)
                [
                  cell(t['title']),
                  cell(people[t['assignedTo']] ?? t['assignedTo']),
                  cell(t['dueOn']),
                  cell(t['priority']),
                  StatusPill(label(t['status'])),
                  t['status'] == 'Open'
                      ? OutlinedButton(
                          onPressed: () => salesAction(
                            context,
                            () => SalesService(w).completeTask(t),
                          ),
                          child: const Text('Complete'),
                        )
                      : cell('—'),
                ],
          ],
        ),
        action: OutlinedButton(
          onPressed: task,
          child: const Text('Add follow-up'),
        ),
      ),
    ]);
  }

  List<Widget> _person(
    MapEntry<String, String> p,
    List<Record> leads,
    List<Record> tasks,
    List<Record> payments,
  ) {
    final x = SalesStats(
      leads: leads,
      tasks: tasks,
      payments: payments,
      month: month,
      employeeId: p.key,
    );
    return [
      cell(p.value),
      cell(x.open),
      cell(x.wins),
      cell(websiteMoney(x.wonValue)),
      cell(websiteMoney(x.collected)),
      cell(
        tasks
            .where((t) => t['assignedTo'] == p.key && t['status'] == 'Open')
            .length,
      ),
    ];
  }
}

/// Owner tracking and credential management share one existing team module.
class TeamWorkspace extends StatefulWidget {
  const TeamWorkspace(this.workspace, {super.key, this.onCredits});
  final Workspace workspace;
  final VoidCallback? onCredits;
  @override
  State<TeamWorkspace> createState() => _TeamWorkspaceState();
}

class _TeamWorkspaceState extends State<TeamWorkspace> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                label: Text('Access & logins'),
                icon: Icon(Icons.manage_accounts_outlined),
              ),
              ButtonSegment(
                value: 1,
                label: Text('Team overview'),
                icon: Icon(Icons.insights_outlined),
              ),
            ],
            selected: {tab},
            onSelectionChanged: (value) => setState(() => tab = value.single),
          ),
        ),
      ),
      Expanded(
        child: tab == 0
            ? WebsiteTeam(widget.workspace)
            : GeneratorMonitor(widget.workspace, onUsage: widget.onCredits),
      ),
    ],
  );
}

class WebsiteTeam extends StatefulWidget {
  const WebsiteTeam(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<WebsiteTeam> createState() => _WebsiteTeamState();
}

class _WebsiteTeamState extends State<WebsiteTeam> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false;
  String? createError;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> create() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      createError = null;
    });
    try {
      await createAssociate(
        widget.workspace,
        name: name.text,
        email: email.text,
        password: password.text,
      );
      if (mounted) {
        name.clear();
        email.clear();
        message(
          context,
          'Generator login created and practice access granted.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => createError = saveErrorMessage(e));
      }
    } finally {
      password.clear();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    if (!w.isOwner) return const Center(child: Text('Owner access required.'));
    return Screen([
      heading(
        context,
        'Team access',
        'Create generator logins and manage access to your practice.',
      ),
      section(
        context,
        'Create a generator login',
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Create an email and temporary password for a new diet plan generator. Passwords are handled by Firebase Authentication and are never stored in practice records.',
              ),
              const SizedBox(height: 24),
              ResponsiveGrid(
                minWidth: 260,
                maxColumns: 2,
                children: [
                  TextFormField(
                    controller: name,
                    enabled: !busy,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  TextFormField(
                    controller: email,
                    enabled: !busy,
                    decoration: const InputDecoration(labelText: 'Login email'),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) =>
                        RegExp(r'^\S+@\S+\.\S+$').hasMatch(v ?? '')
                        ? null
                        : 'Enter a valid email',
                  ),
                  TextFormField(
                    controller: password,
                    enabled: !busy,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Temporary password',
                    ),
                    validator: (v) => (v?.length ?? 0) >= 12
                        ? null
                        : 'Use at least 12 characters',
                  ),
                ],
              ),
              if (createError != null) ...[
                const SizedBox(height: 16),
                SelectableText(
                  createError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: busy ? null : create,
                  child: Text(
                    busy ? 'Creating…' : 'Create login & grant access',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      section(
        context,
        'Connect an existing account',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter an existing Firebase account UID to grant access without changing its credentials.',
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: w.preview ? null : () => TeamAccess(w).add(context),
              child: const Text('Grant existing account access'),
            ),
          ],
        ),
      ),
      section(
        context,
        'Practice members',
        Column(
          children: [
            for (final m in w.list('members'))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label(m['name'])),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label(m['id']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusPill(m['active'] == true ? 'Active' : 'Revoked'),
                        TextButton(
                          onPressed: () async {
                            await salesAction(
                              context,
                              () => TeamAccess(w).setMember(
                                label(m['id']),
                                label(m['name']),
                                m['active'] != true,
                              ),
                            );
                          },
                          child: Text(
                            m['active'] == true
                                ? 'Revoke access'
                                : 'Restore access',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}
