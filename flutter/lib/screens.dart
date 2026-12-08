import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'forms.dart';
import 'design.dart';
import 'fruits.dart';
import 'automation.dart';
import 'studio.dart';
import 'workspace.dart';
import 'sales.dart';
import 'generation_api.dart';
import 'invoice_tools.dart';

class Screen extends StatelessWidget {
  const Screen(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: EdgeInsets.fromLTRB(
      MediaQuery.sizeOf(context).width < 600 ? 18 : 24,
      MediaQuery.sizeOf(context).width < 600 ? 18 : 24,
      MediaQuery.sizeOf(context).width < 600 ? 18 : 24,
      MediaQuery.sizeOf(context).width < 600 ? 32 : 96,
    ),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1660),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );
}

Widget panel(Widget child) => Card(
  child: Padding(padding: const EdgeInsets.all(18), child: child),
);
const websiteEyebrows = {
  'Clients': 'PEOPLE FIRST',
  'Track progress': 'THE JOURNEY MATTERS',
  'Client & business analysis': 'PRACTICE INTELLIGENCE',
  'Notifications': 'A LITTLE HEADS-UP',
  'Settings': 'YOUR WORKSPACE, YOUR WAY',
  'Subscription & credits': 'SUBSCRIPTION & CAPACITY',
  'Billing': 'CLEAR & ORGANISED',
  'Team access': 'WORKSPACE ACCESS',
  'Generator performance': 'OWNER WORKSPACE',
  'Token consumption': 'USAGE & CAPACITY',
};
Widget heading(BuildContext context, String title, String description) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (websiteEyebrows.containsKey(title)) ...[
            Text(
              websiteEyebrows[title]!,
              style: const TextStyle(fontSize: 10, letterSpacing: 2),
            ),
            const SizedBox(height: 12),
          ],
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(description),
        ],
      ),
    );
String dateLabel(Object? at) => at is num
    ? DateTime.fromMillisecondsSinceEpoch(at.toInt())
          .toLocal()
          .toString()
          .split('.')
          .first
    : label(at);
List<Record> recent(Workspace workspace, String collection) =>
    workspace.list(collection)..sort(
      (a, b) =>
          label(b['at'] ?? b['date'] ?? b['started'])
              .compareTo(label(a['at'] ?? a['date'] ?? a['started'])),
    );

class Dashboard extends StatelessWidget {
  const Dashboard(this.workspace, this.go, {super.key});
  final Workspace workspace;
  final ValueChanged<int> go;

  @override
  Widget build(BuildContext context) {
    final clients = workspace.list('clients');
    final plans = workspace.list('plans');
    final entitlement = workspace.get('entitlements/current');
    final activity = recent(workspace, 'activity');
    final theme = Theme.of(context);
    return Screen([
      Text(
        'YOUR PRACTICE, AT A GLANCE',
        style: theme.textTheme.bodySmall?.copyWith(
          letterSpacing: 3,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, box) => Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 16,
          spacing: 20,
          children: [
            SizedBox(
              width: box.maxWidth > 800 ? box.maxWidth - 240 : box.maxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clients.isEmpty
                        ? 'Your practice starts here.'
                        : 'Your practice, moving forward.',
                    style: theme.textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Monitor clients, manage diet plans, and keep your practice moving.',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => go(2),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create diet plan'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 30),
      Container(
        decoration: BoxDecoration(
          color: forest,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 24 : 36,
        ),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DIETOGRAMS WORKSPACE',
                      style: TextStyle(
                        color: Color(0xffb2d6b5),
                        fontSize: 10,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Create a personalised diet plan',
                      style: TextStyle(
                        fontSize: box.maxWidth < 600 ? 28 : 34,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Select a client, configure requirements, and review your generated report.',
                      style: TextStyle(color: Color(0xffc6dfd2), height: 1.7),
                    ),
                    const SizedBox(height: 26),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: const Color(0xff43371a),
                      ),
                      onPressed: () => go(2),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.north_east, size: 18),
                      label: const Text('Create a new diet plan'),
                    ),
                  ],
                ),
              ),
              if (box.maxWidth > 800)
                const Padding(
                  padding: EdgeInsets.only(left: 28),
                  child: _PlanDocuments(),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      ResponsiveGrid(
        minWidth: 190,
        children: [
          for (final (title, value, detail, colour, index) in [
            (
              'Active clients',
              clients.where((c) => c['status'] == 'Active').length,
              'People in your care',
              const Color(0xff55b78a),
              1,
            ),
            (
              'Published plans',
              plans.where((p) => p['status'] == 'Published').length,
              'Ready in client records',
              const Color(0xff78a9da),
              3,
            ),
            (
              'Drafts in progress',
              plans.where((p) => p['status'] == 'Draft').length,
              'Your next thoughtful plan',
              const Color(0xffe9b64d),
              3,
            ),
            (
              'Available credits',
              entitlement['credits'] ?? 0,
              entitlement['tier'] ?? 'No active subscription',
              const Color(0xffae9acf),
              5,
            ),
          ])
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => go(!workspace.isOwner && index == 5 ? 2 : index),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(height: 3, color: colour),
                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text('$value', style: theme.textTheme.headlineLarge),
                          const SizedBox(height: 16),
                          Text('$detail', style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      ResponsiveGrid(
        minWidth: 430,
        maxColumns: 2,
        gap: 22,
        children: [
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your clients',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () => go(1),
                      child: const Text('View all'),
                    ),
                  ],
                ),
                Text(
                  'A little attention goes a long way.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                if (clients.isEmpty)
                  const _EmptyState(
                    Icons.people_outline,
                    'Your first client starts here',
                    'Create a client record to begin a personalised plan.',
                  ),
                for (final client in clients.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: theme.colorScheme.primary.withValues(
                        alpha: .09,
                      ),
                      child: Text(
                        label(client['name']).characters.firstOrNull
                                ?.toUpperCase() ??
                            'C',
                      ),
                    ),
                    title: Text(
                      label(client['name']),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${client['id']} · ${client['goal']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: const Icon(Icons.north_east, size: 18),
                    onTap: () =>
                        openClient(context, workspace, label(client['id'])),
                  ),
              ],
            ),
          ),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Practice pulse', style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Your clients’ progress, one check-in at a time.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                if (workspace.list('checkins').isNotEmpty) ...[
                  Text(
                    '${workspace.list('checkins').length} check-ins recorded',
                  ),
                  Text(
                    'Average adherence: ${(workspace.list('checkins').map((c) => (c['adherence'] as num?)?.toDouble() ?? 0).reduce((a, b) => a + b) / workspace.list('checkins').length).toStringAsFixed(0)}%',
                  ),
                ],
                for (final c in clients.take(3))
                  TextButton(
                    onPressed: () => Progress(workspace).edit(context, c),
                    child: Text('Record check-in · ${c['name']}'),
                  ),
                if (activity.isEmpty)
                  const _EmptyState(
                    Icons.insights_outlined,
                    'Ready when you are',
                    'Your saved activity and client updates appear here.',
                  ),
                for (final item in activity.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history, size: 20),
                    title: Text(
                      '${label(item['action'])} · ${label(item['label'])}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      dateLabel(item['at']),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Recent plans', style: theme.textTheme.titleLarge),
            if (workspace.list('plans').isEmpty)
              const Text('Your saved plans appear here.'),
            for (final p in recent(workspace, 'plans').take(5))
              ListTile(
                title: Text(label(p['name'])),
                subtitle: Text('${p['status']} · ${p['model']}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openReport(context, workspace, p),
              ),
          ],
        ),
      ),
      GenerationHistory(workspace),
      if (workspace.isOwner) ...[
        const SizedBox(height: 24),
        OwnerActivitySummary(workspace),
        SalesSummary(workspace, onOpen: () => go(11)),
      ],
      if (workspace.isOwner &&
          !workspace.preview &&
          workspace.get('settings/profile')['tourDone'] != true)
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome to your workspace',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Start with Clients, complete an assessment in Create diet plan, then review and publish the report. Track progress keeps your follow-ups in one place.',
              ),
              TextButton(
                onPressed: () => persist(
                  context,
                  workspace.save({
                    'settings/profile': {
                      ...workspace.get('settings/profile')..remove('id'),
                      'tourDone': true,
                    },
                  }, workspace.revisions()),
                ),
                child: const Text('Dismiss introduction'),
              ),
            ],
          ),
        ),
    ]);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.icon, this.title, this.description);
  final IconData icon;
  final String title, description;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        const FruitArt(FruitKind.pear),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          description,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _PlanDocuments extends StatelessWidget {
  const _PlanDocuments();
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    height: 215,
    child: Stack(
      children: [
        for (final (index, angle) in [-.15, .12].indexed)
          Positioned(
            left: index * 65 + 10,
            top: index * 10 + 3,
            child: Transform.rotate(
              angle: angle,
              child: Container(
                width: 145,
                height: 195,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xfffffdf2),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22000000), blurRadius: 12),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DIETOGRAMS',
                      style: TextStyle(
                        color: Color(0xff8c8067),
                        fontSize: 7,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Text(
                      index == 0 ? 'CLIENT ASSESSMENT' : 'PERSONALISED PLAN',
                      style: const TextStyle(
                        color: forest,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Container(height: 2, color: gold),
                    const SizedBox(height: 23),
                    for (var line = 0; line < 4; line++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          height: 1,
                          color: const Color(0xffddd7c6),
                        ),
                      ),
                    const Text(
                      'Ready to review',
                      style: TextStyle(color: forest, fontSize: 7),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class PracticeAnalysis extends StatefulWidget {
  const PracticeAnalysis(this.workspace, {super.key});
  final Workspace workspace;
  @override
  State<PracticeAnalysis> createState() => _PracticeAnalysisState();
}

class _PracticeAnalysisState extends State<PracticeAnalysis> {
  String period = 'All time';
  @override
  Widget build(BuildContext context) {
    final w = widget.workspace, clients = w.list('clients');
    DateTime? timestamp(Object? value) => value is num
        ? DateTime.fromMillisecondsSinceEpoch(value.toInt())
        : DateTime.tryParse(label(value));
    bool included(Record r) {
      if (period == 'All time') return true;
      final date = timestamp(
        r['at'] ??
            r['date'] ??
            r['created'] ??
            r['createdAt'] ??
            r['joined'] ??
            r['start'],
      );
      return date != null &&
          !date.isBefore(
            DateTime.now().subtract(
              Duration(days: period == 'Last 30 days' ? 30 : 90),
            ),
          );
    }

    final plans = w.list('plans').where(included).toList(),
        checks = w.list('checkins').where(included).toList();
    final charges = w
        .list('creditLedger')
        .where(included)
        .where((r) => num.tryParse(label(r['delta'] ?? r['amount'])) != null)
        .map((r) => num.parse(label(r['delta'] ?? r['amount'])))
        .where((n) => n < 0)
        .fold<num>(0, (a, b) => a - b);
    Widget groups(String title, String key) {
      final names =
          clients
              .map((c) => label(c[key]))
              .where((s) => s.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      return panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (names.isEmpty) const Text('No client records yet.'),
            for (final name in names)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(name),
                subtitle: LinearProgressIndicator(
                  value: clients.isEmpty
                      ? 0
                      : clients.where((c) => c[key] == name).length /
                            clients.length,
                ),
                trailing: Text(
                  '${clients.where((c) => c[key] == name).length}',
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text('$title · $name')),
                      body: Clients(w, groupKey: key, groupValue: name),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Screen([
      heading(
        context,
        w.isOwner ? 'Client & business analysis' : 'Client analysis',
        'Understand your clients, your practice, and your workload.',
      ),
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: period,
        decoration: const InputDecoration(labelText: 'Reporting period'),
        items: const [
          'All time',
          'Last 30 days',
          'Last 90 days',
        ].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
        onChanged: (p) => setState(() => period = p!),
      ),
      const SizedBox(height: 20),
      ResponsiveGrid(
        minWidth: 200,
        children: [
          for (final (title, value) in [
            (
              'Active clients',
              '${clients.where((c) => c['status'] == 'Active').length}',
            ),
            ('Plans created', '${plans.length}'),
            (
              'Published plans',
              '${plans.where((p) => p['status'] == 'Published').length}',
            ),
            (
              'Average adherence',
              checks.isEmpty
                  ? '—'
                  : '${(checks.fold<double>(0, (a, c) => a + ((c['adherence'] as num?)?.toDouble() ?? 0)) / checks.length).toStringAsFixed(0)}%',
            ),
          ])
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title),
                  const SizedBox(height: 12),
                  Text(value, style: Theme.of(context).textTheme.headlineLarge),
                ],
              ),
            ),
        ],
      ),
      ResponsiveGrid(
        minWidth: 300,
        maxColumns: 2,
        children: [
          groups('Client goals', 'goal'),
          groups('Dietary preferences', 'diet'),
          groups('Client status', 'status'),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Practice activity',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  'Clients in reporting period: ${clients.where(included).length}',
                ),
                Text(
                  'Plan revisions: ${plans.where((p) => label(p['parentId']).isNotEmpty).length}',
                ),
                if (w.isOwner) ...[
                  Text('Credits used: $charges'),
                  Text(
                    'Current subscription: ${w.get('entitlements/current')['tier'] ?? 'None'}',
                  ),
                  Text(
                    'Available credits: ${w.get('entitlements/current')['credits'] ?? 0}',
                  ),
                  const Text(
                    'Payment totals are available from confirmed invoice records only.',
                  ),
                  for (final currency
                      in w
                          .list('invoices')
                          .where(included)
                          .where(
                            (i) => [
                              'Paid',
                              'paid',
                              'Completed',
                            ].contains(i['status']),
                          )
                          .map((i) => label(i['currency']))
                          .toSet())
                    Text(
                      '$currency confirmed spend: ${w.list('invoices').where(included).where((i) => label(i['currency']) == currency && ['Paid', 'paid', 'Completed'].contains(i['status'])).fold<double>(0, (a, i) => a + (num.tryParse(label(i['amount'] ?? i['total']))?.toDouble() ?? 0)).toStringAsFixed(2)}',
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Client engagement',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final c in clients)
              Builder(
                builder: (context) {
                  final history =
                      w
                          .list('checkins')
                          .where((r) => r['clientId'] == c['id'])
                          .toList()
                        ..sort(
                          (a, b) =>
                              label(b['date']).compareTo(label(a['date'])),
                        );
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${c['name']} · ${c['id']}'),
                    subtitle: Text(
                      '${c['goal']} · ${w.list('plans').where((p) => p['clientId'] == c['id']).length} plan versions\nLatest check-in: ${history.firstOrNull?['date'] ?? 'None'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openClient(context, w, label(c['id']), tab: 4),
                  );
                },
              ),
          ],
        ),
      ),
      GenerationHistory(w),
    ]);
  }
}

const setupFields = [
  [
    Field('name', 'Full name'),
    Field('title', 'Professional title'),
    Field('phone', 'Phone'),
  ],
  [
    Field('company', 'Clinic or company name'),
    Field('businessEmail', 'Business email', email: true),
    Field('businessPhone', 'Business phone'),
    Field('address', 'Address'),
    Field('city', 'City'),
    Field('postal', 'Postal code'),
    Field('registration', 'Business registration number', optional: true),
    Field('country', 'Country'),
    Field('timezone', 'Time zone'),
  ],
  [
    Field('qualification', 'Qualification'),
    Field('experience', 'Professional experience', lines: 3),
    Field('yearsExperience', 'Years of experience', min: 0, max: 80),
  ],
];

class Onboarding extends StatelessWidget {
  const Onboarding({required this.workspace, required this.user, super.key});
  final Workspace workspace;
  final User user;
  @override
  Widget build(BuildContext context) {
    final stored = workspace.get('settings/profile')..remove('id');
    final step = ((stored['setupStep'] as num?)?.toInt() ?? 0).clamp(0, 3);
    final initial = {...record(stored['profile']), ...record(stored['setup'])};
    final title = [
      'General profile',
      'Company details',
      'Professional details',
      'Review',
    ][step];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete your profile'),
        actions: [
          TextButton(
            onPressed: FirebaseAuth.instance.signOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: Screen([
        LinearProgressIndicator(value: (step + 1) / 4),
        const SizedBox(height: 20),
        heading(context, title, 'Step ${step + 1} of 4'),
        if (step == 2)
          panel(
            const Text(
              'Certificate upload is pending until file storage is connected.',
            ),
          ),
        if (step == 3)
          panel(
            Text(
              'Review your profile for ${label(initial['name'])} at ${label(initial['company'])}.',
            ),
          ),
        Wrap(
          spacing: 12,
          children: [
            if (step > 0)
              OutlinedButton(
                onPressed: () => persist(
                  context,
                  workspace.save({
                    'settings/profile': {...stored, 'setupStep': step - 1},
                  }, workspace.revisions()),
                ),
                child: const Text('Back'),
              ),
            FilledButton(
              onPressed: () async {
                final revisions = workspace.revisions();
                final values = step == 3
                    ? initial
                    : await editFields(context, title, setupFields[step], {
                        'country': 'India',
                        'timezone': 'Asia/Kolkata',
                        ...initial,
                      });
                if (values == null || !context.mounted) return;
                final setup = {...values}..remove('certification');
                final profile = {
                  ...record(stored['profile']),
                  ...{
                    for (final key in [
                      'name',
                      'title',
                      'phone',
                      'company',
                      'country',
                      'timezone',
                      'qualification',
                      'yearsExperience',
                      'experience',
                    ])
                      if (values.containsKey(key)) key: values[key],
                    'email': values['businessEmail'] ?? user.email ?? '',
                    'certificationStatus':
                        values['certificationStatus'] ?? 'pending-upload',
                  },
                }..remove('certification');
                await persist(
                  context,
                  workspace.save({
                    'settings/profile': {
                      ...stored,
                      'profile': profile,
                      'setup': setup,
                      'setupStep': step == 3 ? 3 : step + 1,
                      'onboarded': step == 3,
                      'tourDone': stored['tourDone'] == true,
                    },
                  }, revisions),
                );
              },
              child: Text(step == 3 ? 'Open dashboard' : 'Complete this step'),
            ),
          ],
        ),
      ]),
    );
  }
}

Future<void> trash(
  BuildContext context,
  Workspace workspace,
  String collection,
  Record item,
) async {
  if (!workspace.isOwner) {
    message(context, 'Only the owner can delete records.');
    return;
  }
  final id = label(item['id']);
  final type = {
    'clients': 'client',
    'plans': 'plan',
    'checkins': 'checkin',
  }[collection]!;
  final revisions = workspace.revisions();
  final title = label(item['name'] ?? item['date']);
  final plans = collection == 'clients'
      ? workspace.list('plans').where((p) => p['clientId'] == id).toList()
      : <Record>[];
  final checkins = collection == 'clients'
      ? workspace.list('checkins').where((p) => p['clientId'] == id).toList()
      : <Record>[];
  if (collection == 'clients' &&
      workspace
          .list('generations')
          .any((job) => job['clientId'] == id && job['status'] == 'Running')) {
    message(context, 'Wait for this client’s generation to finish.');
    return;
  }
  final draft = workspace.get('assessments/$id');
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Move $title to trash?'),
      content: Text(
        collection == 'clients'
            ? 'This also moves their plans, questionnaire and check-ins. Restore them in Settings.'
            : 'You can restore this item in Settings.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Move to trash'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final trashId = newId('TRASH');
  await persist(
    context,
    workspace.action(
      {
        '$collection/$id': null,
        for (final plan in plans) 'plans/${plan['id']}': null,
        for (final checkin in checkins) 'checkins/${checkin['id']}': null,
        if (collection == 'clients' && draft.isNotEmpty)
          'assessments/$id': null,
        if (collection == 'checkins')
          ...checkinWeight(workspace, label(item['clientId']), removing: id),
        'trash/$trashId': {
          'id': trashId,
          'type': type,
          'label': title,
          'record': item,
          'at': DateTime.now().millisecondsSinceEpoch,
          'plans': plans,
          'progress': checkins,
          if (collection == 'clients' && draft.isNotEmpty) 'intake': draft,
        },
      },
      revisions,
      action: 'Moved to trash',
      entity: type,
      title: title,
    ),
  );
}

Map<String, Record> checkinWeight(
  Workspace workspace,
  String clientId, {
  Record? incoming,
  String? removing,
}) {
  final client = workspace.get('clients/$clientId');
  if (client.isEmpty) return {};
  final records = workspace
      .list('checkins')
      .where(
        (checkin) =>
            checkin['clientId'] == clientId &&
            checkin['id'] != removing &&
            checkin['id'] != incoming?['id'],
      )
      .toList();
  if (incoming != null) records.add(incoming);
  records.sort(
    (a, b) => '${a['date']}/${a['id']}'.compareTo('${b['date']}/${b['id']}'),
  );
  final baseline = client['checkinBaselineWeight'] ?? client['weight'];
  return {
    'clients/$clientId': {
      ...client,
      'checkinBaselineWeight': baseline,
      'weight': records.isEmpty ? baseline : records.last['weight'],
    },
  };
}

class Clients extends StatefulWidget {
  const Clients(
    this.workspace, {
    super.key,
    this.globalSearch = '',
    this.initialClientId,
    this.initialTab = 0,
    this.groupKey,
    this.groupValue,
    this.detailsOnly = false,
  });
  final bool detailsOnly;
  final String? initialClientId;
  final String? groupKey, groupValue;
  final int initialTab;
  final Workspace workspace;
  final String globalSearch;
  @override
  State<Clients> createState() => _ClientsState();
}

class _ClientsState extends State<Clients> {
  String search = '', selected = '', filter = 'All';
  Workspace get workspace => widget.workspace;
  Future<void> edit([Record? existing]) async {
    final revisions = workspace.revisions();
    final values = await editFields(
      context,
      existing == null ? 'Add client' : 'Edit client',
      clientFields,
      existing ?? {'status': 'Active', 'cuisine': 'Indian'},
    );
    if (values == null || !mounted) return;
    final known = revisions.keys.toSet();
    var number = 1001;
    while (known.contains('clients/DIA-$number')) {
      number++;
    }
    final id = label(existing?['id'] ?? 'DIA-$number');
    values['id'] = id;
    values['joined'] ??= DateTime.now().toIso8601String().split('T').first;
    final changes = <String, Record>{'clients/$id': values};
    final draft = workspace.get('assessments/$id');
    if (existing != null && draft.isNotEmpty && draft['step'] != 5) {
      final answers = record(draft['answers']);
      const fields = {
        'name': 'clientName',
        'age': 'age',
        'gender': 'gender',
        'height': 'height',
        'weight': 'weight',
        'goal': 'goal',
        'gymName': 'gymName',
        'allergies': 'allergies',
        'conditions': 'medicalHistory',
      };
      for (final field in fields.entries) {
        if (values[field.key] != existing[field.key]) {
          answers[field.value] = values[field.key];
        }
      }
      changes['assessments/$id'] = {...draft, 'answers': answers};
    }
    final saved = await persist(
      context,
      workspace.action(
        changes,
        revisions,
        action: existing == null ? 'Created' : 'Updated',
        entity: 'Client',
        title: label(values['name']),
      ),
    );
    if (saved && mounted) {
      if (MediaQuery.sizeOf(context).width < 600 && !widget.detailsOnly) {
        openClient(context, workspace, id);
      } else {
        setState(() => selected = id);
      }
    }
  }

  int tab = 0;
  @override
  void initState() {
    super.initState();
    selected = widget.initialClientId ?? '';
    tab = widget.initialTab;
  }

  @override
  void didUpdateWidget(covariant Clients oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.globalSearch != widget.globalSearch) search = '';
  }

  @override
  Widget build(BuildContext context) {
    final client = workspace.get('clients/$selected');
    final query = (search.isEmpty ? widget.globalSearch : search)
        .trim()
        .toLowerCase();
    final clients = workspace
        .list('clients')
        .where(
          (item) =>
              (filter == 'All' || item['status'] == filter) &&
              (widget.groupKey == null ||
                  label(item[widget.groupKey]) == widget.groupValue) &&
              '${item['id']} ${item['name']}'.toLowerCase().contains(query),
        )
        .toList();
    final theme = Theme.of(context);
    final directory = panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: ValueKey(widget.globalSearch),
            onChanged: (value) => setState(() => search = value),
            decoration: InputDecoration(
              labelText: 'Search client name or ID',
              hintText: widget.globalSearch,
              prefixIcon: const Icon(Icons.search, size: 20),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final status in ['All', 'Active', 'Paused', 'Archived'])
                ChoiceChip(
                  label: Text(status, style: const TextStyle(fontSize: 11)),
                  selected: filter == status,
                  onSelected: (_) => setState(() => filter = status),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text('${clients.length} clients', style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (clients.isEmpty)
            const _EmptyState(
              Icons.search,
              'No matching clients',
              'Add a client or try another search.',
            ),
          if (clients.isNotEmpty)
            SizedBox(
              height: (clients.length * 82.0).clamp(82, 570),
              child: ListView(
                children: [
                  for (final item in clients)
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      selected: selected == item['id'],
                      selectedTileColor: theme.colorScheme.primary.withValues(
                        alpha: .08,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primary.withValues(
                          alpha: .08,
                        ),
                        child: Text(
                          label(item['name']).characters.firstOrNull
                                  ?.toUpperCase() ??
                              'C',
                        ),
                      ),
                      title: Text(
                        label(item['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        label(item['id']),
                        maxLines: 1,
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () {
                        if (MediaQuery.sizeOf(context).width < 600 &&
                            !widget.detailsOnly) {
                          openClient(context, workspace, label(item['id']));
                        } else {
                          setState(() => selected = label(item['id']));
                        }
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    final details = panel(
      client.isEmpty
          ? const _EmptyState(
              Icons.folder_open_outlined,
              'Every client, in one place',
              'Select a client to view their details, questionnaire, and diet plans.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 20,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label(client['name']),
                          style: theme.textTheme.headlineMedium,
                        ),
                        Text(selected, style: theme.textTheme.bodySmall),
                      ],
                    ),
                    StatusPill(label(client['status'])),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => openIntake(context, workspace, selected),
                      icon: const Icon(Icons.add),
                      label: const Text('Create diet plan'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => edit(client),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit client'),
                    ),
                    if (workspace.isOwner)
                      TextButton.icon(
                        onPressed: () =>
                            trash(context, workspace, 'clients', client),
                        icon: const Icon(Icons.delete_outline, size: 17),
                        label: const Text('Move to trash'),
                      ),
                  ],
                ),
                const Divider(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (index, title) in [
                      'Overview',
                      'Client details',
                      'Questionnaire',
                      'Diet plans',
                      'Plan history',
                      'Progress',
                      'Notes',
                    ].indexed)
                      ChoiceChip(
                        label: Text(title),
                        selected: tab == index,
                        onSelected: (_) => setState(() => tab = index),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (tab == 1)
                  ResponsiveGrid(
                    minWidth: 200,
                    maxColumns: 2,
                    children: [
                      for (final field in clientFields.skip(1))
                        if (label(client[field.key]).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  field.title,
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 4),
                                SelectableText(label(client[field.key])),
                              ],
                            ),
                          ),
                    ],
                  ),
                if (tab == 3) ...[
                  if (!workspace
                      .list('plans')
                      .any((p) => p['clientId'] == selected))
                    const _EmptyState(
                      Icons.description_outlined,
                      'No diet plans yet',
                      'Published plans and drafts for this client appear here.',
                    ),
                  for (final plan
                      in workspace
                          .list('plans')
                          .where((p) => p['clientId'] == selected))
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: Text(label(plan['name'])),
                      subtitle: Text('${plan['status']} · ${plan['model']}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openReport(context, workspace, plan),
                    ),
                ],
                if (tab == 0) ...[
                  Text(
                    '${client['goal']} · ${client['diet']}',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Current weight: ${client['weight']} kg · Target: ${client['target']} kg',
                  ),
                  Text(
                    '${workspace.list('plans').where((p) => p['clientId'] == selected).length} plan versions · ${workspace.list('checkins').where((p) => p['clientId'] == selected).length} check-ins',
                  ),
                ],
                if (tab == 4) PlanHistory(workspace, client),
                if (tab == 5) ClientProgress(workspace, client),
                if (tab == 6) ...[
                  Text('Practitioner notes', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  SelectableText(
                    label(client['notes']).isEmpty
                        ? 'No practitioner notes yet.'
                        : label(client['notes']),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => edit(client),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit notes'),
                    ),
                  ),
                ],
                if (tab == 2)
                  for (final section in intake)
                    ExpansionTile(
                      title: Text(section.$1),
                      children: [
                        for (final field in section.$2)
                          ListTile(
                            title: Text(
                              field.title,
                              style: theme.textTheme.bodySmall,
                            ),
                            subtitle: Text(
                              label(
                                record(
                                      workspace.get(
                                        'assessments/$selected',
                                      )['answers'],
                                    )[field.key] ??
                                    record(client['intake'])[field.key],
                              ),
                            ),
                          ),
                      ],
                    ),
              ],
            ),
    );
    if (widget.detailsOnly) return Screen([details]);
    return Screen([
      heading(
        context,
        'Clients',
        'A complete picture of the people in your care.',
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: edit,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add client'),
        ),
      ),
      const SizedBox(height: 24),
      LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 850
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 335, child: directory),
                  const SizedBox(width: 20),
                  Expanded(child: details),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [directory, if (selected.isNotEmpty) details],
              ),
      ),
    ]);
  }
}

void openClient(
  BuildContext context,
  Workspace workspace,
  String id, {
  int tab = 0,
}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Client record')),
        body: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: workspace,
            builder: (_, _) => Clients(
              workspace,
              initialClientId: id,
              initialTab: tab,
              detailsOnly: true,
            ),
          ),
        ),
      ),
    ),
  );
}

class PlanHistory extends StatelessWidget {
  const PlanHistory(this.workspace, this.client, {super.key});
  final Workspace workspace;
  final Record client;
  @override
  Widget build(BuildContext context) {
    final plans =
        workspace
            .list('plans')
            .where((p) => p['clientId'] == client['id'])
            .toList()
          ..sort(
            (a, b) => ((b['version'] as num?) ?? 0).compareTo(
              (a['version'] as num?) ?? 0,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Plan & revision history',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (plans.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No diet plans yet.'),
          ),
        for (final plan in plans)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    label(plan['name']),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Version ${plan['version'] ?? 1} · ${plan['status']} · ${plan['model']}',
                  ),
                  Text(
                    '${plan['start'] ?? ''} · ${plan['days'] ?? ''} days · ${plan['calories'] ?? ''} kcal',
                  ),
                  if (label(plan['parentId']).isNotEmpty)
                    Text('Previous plan: ${plan['parentId']}'),
                  if (label(plan['revisionReason']).isNotEmpty)
                    Text('Revision: ${plan['revisionReason']}'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => openReport(context, workspace, plan),
                        child: const Text('Open document'),
                      ),
                      TextButton(
                        onPressed: () => openIntake(
                          context,
                          workspace,
                          label(client['id']),
                          revisionPlan: plan,
                        ),
                        child: const Text('Revise plan'),
                      ),
                      TextButton(
                        onPressed: () => showAssessment(context, plan),
                        child: const Text('Questionnaire snapshot'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        GenerationHistory(workspace, clientId: label(client['id'])),
      ],
    );
  }
}

void showAssessment(BuildContext context, Record plan) {
  final input = record(plan['input']);
  final answers = record(plan['intake']).isNotEmpty
      ? record(plan['intake'])
      : record(input['intake']).isNotEmpty
      ? record(input['intake'])
      : record(plan['questionnaire']).isNotEmpty
      ? record(plan['questionnaire'])
      : input;
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Saved questionnaire snapshot'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (answers.isEmpty)
                const Text(
                  'This plan does not contain a questionnaire snapshot. The current client assessment may have changed since generation.',
                ),
              for (final section in intake) ...[
                Text(
                  section.$1,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final f in section.$2)
                  if (answers.containsKey(f.key))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text('${f.title}: ${answers[f.key]}'),
                    ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class ClientProgress extends StatelessWidget {
  const ClientProgress(this.workspace, this.client, {super.key});
  final Workspace workspace;
  final Record client;
  @override
  Widget build(BuildContext context) {
    final records =
        workspace
            .list('checkins')
            .where((c) => c['clientId'] == client['id'])
            .toList()
          ..sort((a, b) => label(a['date']).compareTo(label(b['date'])));
    final latest = records.lastOrNull;
    final weights = records
        .map((r) => (r['weight'] as num?)?.toDouble() ?? 0)
        .toList();
    final low =
        weights.fold<double>(double.infinity, (a, b) => a < b ? a : b) - 1;
    final high =
        weights.fold<double>(double.negativeInfinity, (a, b) => a > b ? a : b) +
        1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (latest != null)
          ResponsiveGrid(
            minWidth: 150,
            maxColumns: 3,
            children: [
              for (final (name, value) in [
                ('Latest weight', '${latest['weight']} kg'),
                (
                  'Change',
                  '${(weights.last - weights.first).toStringAsFixed(1)} kg',
                ),
                ('Plan adherence', '${latest['adherence']}%'),
              ])
                panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name),
                      Text(
                        value,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        if (records.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Record a first check-in to start the timeline.'),
          ),
        if (records.isNotEmpty) ...[
          Text(
            'Weight over time',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 175,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (i, r) in records.indexed)
                  SizedBox(
                    width: 100,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('${r['weight']} kg'),
                        Container(
                          width: 28,
                          height: 30 + (weights[i] - low) / (high - low) * 90,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        Text(
                          label(r['date']),
                          style: const TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        for (final r in records.reversed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${r['date']} · ${r['weight']} kg'),
            subtitle: Text(
              '${r['adherence']}% adherence · Energy ${r['energy']}/5\n${label(r['notes'])}',
            ),
            onTap: () => Progress(workspace).edit(context, client, r),
            trailing: workspace.isOwner
                ? IconButton(
                    tooltip: 'Move to trash',
                    onPressed: () => trash(context, workspace, 'checkins', r),
                    icon: const Icon(Icons.delete_outline),
                  )
                : null,
          ),
        for (final r in records.reversed)
          if (label(r['planId']).isNotEmpty &&
              workspace.get('plans/${r['planId']}').isNotEmpty)
            TextButton(
              onPressed: () => openReport(
                context,
                workspace,
                workspace.get('plans/${r['planId']}'),
              ),
              child: Text(
                'View linked plan · ${workspace.get('plans/${r['planId']}')['name']}',
              ),
            ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => Progress(workspace).edit(context, client),
              icon: const Icon(Icons.add),
              label: const Text('Record check-in'),
            ),
            TextButton(
              onPressed: () =>
                  openClient(context, workspace, label(client['id']), tab: 4),
              child: const Text('Plan & revision history'),
            ),
          ],
        ),
      ],
    );
  }
}

class Progress extends StatelessWidget {
  const Progress(this.workspace, {super.key});
  final Workspace workspace;
  Future<void> edit(BuildContext context, Record client, [Record? item]) async {
    final id = label(item?['id'] ?? newId('CHECK'));
    final revisions = workspace.revisions();
    final linkedPlans = <String, String>{'None': ''};
    for (final plan
        in workspace
            .list('plans')
            .where((plan) => plan['clientId'] == client['id'])) {
      linkedPlans['${plan['name']} · ${plan['id']}'] = label(plan['id']);
    }
    final currentPlan = linkedPlans.entries
        .where((entry) => entry.value == item?['planId'])
        .firstOrNull;
    final values = await editFields(
      context,
      item == null ? 'Add check-in' : 'Edit check-in',
      [
        const Field('date', 'Date (YYYY-MM-DD)'),
        const Field('weight', 'Weight (kg)', min: 1, max: 400),
        const Field('adherence', 'Adherence (%)', min: 0, max: 100),
        const Field('energy', 'Energy', min: 1, max: 5, whole: true),
        Field(
          'linkedPlan',
          'Linked plan version',
          options: linkedPlans.keys.toList(),
        ),
        const Field('notes', 'Notes', lines: 3, optional: true),
      ],
      {
        'date': DateTime.now().toIso8601String().split('T').first,
        'weight': client['weight'],
        ...?item,
        'linkedPlan': currentPlan?.key ?? 'None',
      },
    );
    if (values == null || !context.mounted) return;
    final date = label(values['date']);
    if (DateTime.tryParse(date)?.toIso8601String().split('T').first != date) {
      message(context, 'Enter a valid date as YYYY-MM-DD.');
      return;
    }
    final clientId = label(client['id']);
    final planId = linkedPlans[values.remove('linkedPlan')] ?? '';
    if (planId.isNotEmpty && workspace.get('plans/$planId').isEmpty) {
      message(context, 'This plan is no longer available.');
      return;
    }
    values.addAll({'id': id, 'clientId': clientId, 'planId': planId});
    await persist(
      context,
      workspace.action(
        {
          'checkins/$id': values,
          ...checkinWeight(workspace, clientId, incoming: values),
        },
        revisions,
        action: item == null ? 'Created' : 'Updated',
        entity: 'Check-in',
        title: label(client['name']),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Screen([
    heading(
      context,
      'Track progress',
      'Make room for the small wins and the bigger picture.',
    ),
    if (workspace.list('clients').isEmpty)
      panel(const Text('Add a client to start tracking progress.')),
    for (final client in workspace.list('clients'))
      panel(
        ExpansionTile(
          title: Text(label(client['name'])),
          subtitle: Text('${client['id']} · ${client['goal']}'),
          children: [ClientProgress(workspace, client)],
        ),
      ),
  ]);
}

class Subscription extends StatelessWidget {
  const Subscription(this.workspace, {super.key});
  final Workspace workspace;
  @override
  Widget build(BuildContext context) {
    final current = workspace.get('entitlements/current');
    return Screen([
      heading(
        context,
        'Subscription and credits',
        'Your subscription and credit balance are synced from your workspace.',
      ),
      panel(
        Text(
          'Current tier: ${current['tier'] ?? 'None'} · ${current['credits'] ?? 0} credits',
        ),
      ),
      const SizedBox(height: 16),
      ResponsiveGrid(
        minWidth: 250,
        maxColumns: 3,
        children: [
          for (final (tier, description, features) in const [
            (
              'Standard',
              'Core nutrition planning',
              [
                'Personalised diet plans',
                'Client questionnaires',
                'Report customisation',
              ],
            ),
            (
              'Pro',
              'Advanced planning',
              ['Advanced model tier', 'Plan revisions', 'Progress tracking'],
            ),
            (
              'Plus',
              'Highest planning tier',
              [
                'Highest model tier',
                'Detailed assessments',
                'Practice reporting',
              ],
            ),
          ])
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tier,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (current['tier'] == tier) const StatusPill('Current'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${const {'Standard': 3, 'Pro': 5, 'Plus': 8}[tier]} credits per generation',
                  ),
                  const Text(
                    'Independent credit top-ups · Editable reports and exports',
                    style: TextStyle(fontSize: 12),
                  ),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Divider(),
                  for (final feature in features)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check,
                            size: 17,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              feature,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  const OutlinedButton(
                    onPressed: null,
                    child: Text('Checkout unavailable'),
                  ),
                ],
              ),
            ),
        ],
      ),
      panel(
        const Text(
          'Plan changes and credit purchases will be available after checkout is connected.',
        ),
      ),
      heading(context, 'Credit history', 'Confirmed credit transactions'),
      if (workspace.list('creditLedger').isEmpty)
        panel(const Text('No transactions yet.')),
      for (final item in recent(workspace, 'creditLedger'))
        ListTile(
          title: Text(
            label(
              item['label'] ??
                  item['description'] ??
                  item['type'] ??
                  item['id'],
            ),
          ),
          subtitle: Text(dateLabel(item['date'] ?? item['at'])),
          trailing: Text(
            label(item['amount'] ?? item['delta'] ?? item['credits']),
          ),
        ),
    ]);
  }
}

class Billing extends StatelessWidget {
  const Billing(this.workspace, {super.key});
  final Workspace workspace;
  @override
  Widget build(BuildContext context) => Screen([
    heading(
      context,
      'Billing',
      'Review confirmed invoices and payment history.',
    ),
    Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: workspace.list('invoices').isEmpty
            ? null
            : () => downloadInvoices(context, recent(workspace, 'invoices')),
        icon: const Icon(Icons.download_outlined),
        label: const Text('Export invoice history'),
      ),
    ),
    const SizedBox(height: 16),
    if (workspace.list('invoices').isEmpty)
      panel(const Text('No invoices yet.')),
    for (final invoice in recent(workspace, 'invoices'))
      Card(
        child: ListTile(
          onTap: () => showInvoice(context, invoice),
          title: Text(label(invoice['number'] ?? invoice['id'])),
          subtitle: Text(
            '${dateLabel(invoice['date'] ?? invoice['at'])} · ${label(invoice['status'])}',
          ),
          trailing: Text(
            '${label(invoice['currency'])} ${label(invoice['amount'] ?? invoice['total'])}',
          ),
        ),
      ),
  ]);
}

String notificationReadPath(Workspace w, Object? id) => w.isOwner
    ? 'notificationReads/$id'
    : 'personalNotificationReads/${w.uid}--$id';
Record notificationReadPayload(Workspace w, Object? id, bool read) => w.isOwner
    ? {'id': id, 'read': read}
    : {
        'id': '${w.uid}--$id',
        'notificationId': id,
        'actorId': w.uid,
        'read': read,
      };
Future<void> markAllRead(BuildContext context, Workspace workspace) async {
  final notes = workspace
      .list('notifications')
      .where(
        (n) =>
            workspace.get(notificationReadPath(workspace, n['id']))['read'] !=
            true,
      )
      .toList();
  for (var start = 0; start < notes.length; start += 10) {
    final batch = notes.skip(start).take(10);
    if (!context.mounted) return;
    final ok = await persist(
      context,
      workspace.save({
        for (final n in batch)
          notificationReadPath(workspace, n['id']): notificationReadPayload(
            workspace,
            n['id'],
            true,
          ),
      }, workspace.revisions()),
    );
    if (!ok) return;
  }
}

class Notifications extends StatelessWidget {
  const Notifications(this.workspace, {super.key});
  final Workspace workspace;
  @override
  Widget build(BuildContext context) => Screen([
    heading(
      context,
      'Notifications',
      workspace.isOwner ? 'The updates that help keep your practice moving.' : 'Updates for your shared practice. Read status is personal to your account.',
    ),
    Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton(
        onPressed: workspace.list('notifications').isEmpty
            ? null
            : () => markAllRead(context, workspace),
        child: const Text('Mark all as read'),
      ),
    ),
    const SizedBox(height: 16),
    if (workspace.isOwner) FollowUpSettings(workspace),
    if (workspace.list('notifications').isEmpty)
      panel(const Text('You are all caught up.')),
    for (final item in recent(workspace, 'notifications'))
      Card(
        child: ListTile(
          onTap: label(item['clientId']).isEmpty
              ? null
              : () => openClient(
                  context,
                  workspace,
                  label(item['clientId']),
                  tab: 4,
                ),
          title: Text(label(item['title'] ?? item['name'])),
          subtitle: Text(
            label(
              item['detail'] ??
                  item['description'] ??
                  item['body'] ??
                  item['message'],
            ),
          ),
          trailing: IconButton(
            tooltip: 'Toggle read',
            icon: Icon(
              workspace.get(
                        notificationReadPath(workspace, item['id']),
                      )['read'] ==
                      true
                  ? Icons.mark_email_read_outlined
                  : Icons.mark_email_unread_outlined,
            ),
            onPressed: () => persist(
              context,
              workspace.save({
                notificationReadPath(
                  workspace,
                  item['id'],
                ): notificationReadPayload(
                  workspace,
                  item['id'],
                  workspace.get(
                        notificationReadPath(workspace, item['id']),
                      )['read'] !=
                      true,
                ),
              }, workspace.revisions()),
            ),
          ),
        ),
      ),
  ]);
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen(
    this.workspace, {
    super.key,
    this.onTheme,
    this.onTour,
    this.onSignOut,
  });
  final VoidCallback? onTheme, onTour, onSignOut;
  final Workspace workspace;
  Future<void> restore(BuildContext context, Record entry) async {
    final type = label(entry['type']);
    final collection = {
      'client': 'clients',
      'plan': 'plans',
      'checkin': 'checkins',
    }[type];
    final item = record(entry['record']);
    if (collection == null || item['id'] == null) return;
    final path = '$collection/${item['id']}';
    if (workspace.get(path).isNotEmpty ||
        (type != 'client' &&
            workspace.get('clients/${item['clientId']}').isEmpty)) {
      message(
        context,
        'Restore the client first, and check that this item does not already exist.',
      );
      return;
    }
    final draft = record(entry['intake']);
    await persist(
      context,
      workspace.action(
        {
          path: item,
          if (type == 'client') ...{
            for (final plan in entry['plans'] as List? ?? [])
              'plans/${plan['id']}': record(plan),
            for (final checkin in entry['progress'] as List? ?? [])
              'checkins/${checkin['id']}': record(checkin),
            if (draft.isNotEmpty) 'assessments/${item['id']}': draft,
          },
          if (type == 'checkin')
            ...checkinWeight(
              workspace,
              label(item['clientId']),
              incoming: item,
            ),
          'trash/${entry['id']}': null,
        },
        workspace.revisions(),
        action: 'Restored',
        entity: type,
        title: label(entry['label']),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = workspace.get('settings/profile')..remove('id');
    final profile = record(settings['profile']);
    return Screen([
      heading(
        context,
        'Practice settings',
        'Manage your profile, saved preferences and workspace history.',
      ),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Workspace connection',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final (name, status) in [
              (
                'Account sign-in',
                workspace.preview ? 'Preview only' : 'Connected',
              ),
              (
                'Workspace storage',
                workspace.live ? 'Connected' : 'Not connected',
              ),
              (
                'Diet-plan generation',
                GenerationApi.configuredEndpoint.isEmpty
                    ? 'Not connected'
                    : 'Configured — verify service',
              ),
              ('Billing', 'Not connected'),
              ('File uploads', 'Not connected'),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(name),
                trailing: Text(
                  status,
                  style: Theme.of(context).textTheme.bodySmall,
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
              'Professional credibility',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('${profile['yearsExperience'] ?? 0} years of experience'),
            Text(label(profile['experience'])),
            const Text(
              'Certification pending upload. Secure file storage is not connected. No credential has been verified.',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () async {
                  final revisions = workspace.revisions();
                  final values = await editFields(
                    context,
                    'Professional credibility',
                    const [
                      Field(
                        'yearsExperience',
                        'Years of experience',
                        min: 0,
                        max: 80,
                        whole: true,
                      ),
                      Field('qualification', 'Qualification'),
                      Field('experience', 'Professional experience', lines: 4),
                    ],
                    profile,
                  );
                  if (values != null && context.mounted) {
                    await persist(
                      context,
                      workspace.save({
                        'settings/profile': {...settings, 'profile': values},
                      }, revisions),
                    );
                  }
                },
                child: const Text('Edit professional details'),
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
              'Appearance & guidance',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: onTheme,
                  icon: const Icon(Icons.contrast),
                  label: const Text('Switch light / dark theme'),
                ),
                OutlinedButton(
                  onPressed: onTour,
                  child: const Text('Start workspace tour'),
                ),
                TextButton(onPressed: onSignOut, child: const Text('Sign out')),
              ],
            ),
          ],
        ),
      ),
      Card(
        child: ListTile(
          title: Text(label(profile['name'])),
          subtitle: Text(label(profile['company'])),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () async {
            final revisions = workspace.revisions();
            final values = await editFields(context, 'Practice profile', const [
              Field('name', 'Full name'),
              Field('title', 'Professional title'),
              Field('company', 'Practice name'),
              Field('email', 'Contact email', email: true),
              Field('phone', 'Phone', optional: true),
              Field('country', 'Country'),
              Field('timezone', 'Time zone'),
            ], profile);
            if (values == null || !context.mounted) return;
            values.remove('certification');
            await persist(
              context,
              workspace.save({
                'settings/profile': {...settings, 'profile': values},
              }, revisions),
            );
          },
        ),
      ),
      const SizedBox(height: 20),
      heading(
        context,
        'Trash',
        'Restore deleted clients, plans and check-ins.',
      ),
      if (workspace.list('trash').isEmpty) panel(const Text('Trash is empty.')),
      for (final item in recent(workspace, 'trash'))
        ListTile(
          title: Text(label(item['label'])),
          subtitle: Text(label(item['type'])),
          trailing: TextButton(
            onPressed: () => restore(context, item),
            child: const Text('Restore'),
          ),
        ),
      const SizedBox(height: 20),
      heading(context, 'Workspace history', 'Recent saves and changes'),
      for (final item in recent(workspace, 'activity'))
        ListTile(
          title: Text('${label(item['action'])} · ${label(item['label'])}'),
          subtitle: Text(dateLabel(item['at'])),
        ),
    ]);
  }
}
