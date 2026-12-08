import 'credits.dart';
import 'generator_monitor.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'workspace.dart';
import 'screens.dart';
import 'design.dart';
import 'website_business.dart';
import 'studio.dart' show openReport;

class WebsiteDashboard extends StatelessWidget {
  const WebsiteDashboard(this.workspace, this.go, {super.key});
  final Workspace workspace;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) {
    final w = workspace,
        clients = w.list('clients'),
        plans = w.list('plans'),
        checks = w.list('checkins'),
        theme = Theme.of(context);
    final profile = record(w.get('settings/profile')['profile']),
        current = w.get('entitlements/current');
    final name = label(profile['name'])
        .replaceFirst('Dr. ', '')
        .split(' ')
        .first;
    return Screen([
      const Text(
        'YOUR PRACTICE, AT A GLANCE',
        style: TextStyle(
          fontSize: 10,
          letterSpacing: 2.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 16,
        children: [
          heading(
            context,
            name.isEmpty
                ? 'Your practice starts here.'
                : 'Good to see you, $name.',
            'Monitor clients, manage diet plans, and keep your practice moving.',
          ),
          FilledButton.icon(
            onPressed: () => go(3),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Create diet plan'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 24 : 30,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border.all(color: theme.colorScheme.outline),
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
                      'DIETOGRAMS WORKSPACE',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Create a personalised diet plan',
                      style: TextStyle(
                        fontSize: box.maxWidth < 600 ? 29 : 32,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Select a client, configure requirements, and review your generated report.',
                      style: TextStyle(fontSize: 13, height: 1.75),
                    ),
                    const SizedBox(height: 26),
                    FilledButton.icon(
                      onPressed: () => go(3),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.north_east, size: 17),
                      label: const Text('Create a new diet plan'),
                    ),
                  ],
                ),
              ),
              if (box.maxWidth > 850)
                const Padding(
                  padding: EdgeInsets.only(left: 36),
                  child: ReportIllustration(),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      ResponsiveGrid(
        minWidth: 175,
        children: [
          _metric(
            context,
            'Active clients',
            '${clients.where((c) => c['status'] == 'Active').length}',
            'People in your care',
            const Color(0xff63b68a),
          ),
          _metric(
            context,
            'Published plans',
            '${plans.where((p) => p['status'] == 'Published').length}',
            'Ready in client records',
            const Color(0xff79a8d3),
          ),
          _metric(
            context,
            'Drafts in progress',
            '${plans.where((p) => p['status'] == 'Draft').length}',
            'Your next thoughtful plan',
            const Color(0xffe6b359),
          ),
          _metric(
            context,
            'Available credits',
            '${current['credits'] ?? 0}',
            label(current['tier']).isEmpty
                ? 'No active subscription'
                : '${current['tier']} subscription',
            const Color(0xffa195ca),
          ),
        ],
      ),
      ResponsiveGrid(
        minWidth: 400,
        maxColumns: 2,
        children: [
          section(
            context,
            'Your clients',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'A little attention goes a long way.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 18),
                websiteTable(
                  ['CLIENT', 'GOAL', 'STATUS', ''],
                  [
                    for (final c in clients.take(5))
                      [
                        TextButton(
                          onPressed: () =>
                              openClient(context, w, label(c['id'])),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label(c['name'])),
                              Text(
                                label(c['id']),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        cell(c['goal']),
                        StatusPill(label(c['status'])),
                        IconButton(
                          tooltip: 'Open client',
                          onPressed: () =>
                              openClient(context, w, label(c['id'])),
                          icon: const Icon(Icons.north_east, size: 17),
                        ),
                      ],
                  ],
                  empty: 'Add a client to start your practice.',
                ),
              ],
            ),
            action: TextButton(
              onPressed: () => go(1),
              child: const Text('View all →'),
            ),
          ),
          section(
            context,
            'Practice pulse',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your clients’ progress, one check-in at a time.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 28),
                Text(
                  checks.isEmpty
                      ? 'NO CHECK-INS YET'
                      : '${checks.length} CHECK-INS RECORDED',
                  style: const TextStyle(fontSize: 10, letterSpacing: 1.5),
                ),
                const SizedBox(height: 16),
                Text(
                  checks.isEmpty
                      ? 'A clear view starts with the first check-in.'
                      : 'Keep their progress in view.',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Record weight, energy and adherence to start tracking progress.',
                ),
                const SizedBox(height: 22),
                OutlinedButton.icon(
                  onPressed: () => go(4),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add a check-in'),
                ),
              ],
            ),
          ),
          section(
            context,
            'Recent plans',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pick up where you left off.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 14),
                if (plans.isEmpty)
                  const Text(
                    'Your drafts and published plans will appear here.',
                  ),
                for (final p in plans.reversed.take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.description_outlined,
                      color: Color(0xff705399),
                    ),
                    title: Text(
                      label(p['name']),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${w.get('clients/${p['clientId']}')['name']} · ${p['days']} days',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: TextButton(
                      onPressed: () => openReport(context, w, p),
                      child: const Text('Open →'),
                    ),
                  ),
              ],
            ),
            action: TextButton(
              onPressed: () => go(2),
              child: const Text('All plans →'),
            ),
          ),
          section(
            context,
            'Keep the conversation going.',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Record a check-in, celebrate a win, or follow up on a client’s plan.',
                ),
                const SizedBox(height: 22),
                OutlinedButton.icon(
                  onPressed: () => go(4),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add a check-in'),
                ),
              ],
            ),
          ),
        ],
      ),
      GeneratorActivitySummary(w, () => go(w.isOwner ? 11 : 10)),
      CreditsSummary(w, onOpen: () => go(10)),
    ]);
  }

  Widget _metric(
    BuildContext context,
    String title,
    String value,
    String detail,
    Color colour,
  ) => Card(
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
              Text(title, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 16),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(detail, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}

class ReportIllustration extends StatelessWidget {
  const ReportIllustration({super.key});
  Widget paper(BuildContext context, String title, double angle) =>
      Transform.rotate(
        angle: angle * math.pi / 180,
        child: Container(
          width: 140,
          height: 210,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(3),
            boxShadow: const [
              BoxShadow(
                blurRadius: 16,
                color: Color(0x14000000),
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DIETOGRAMS / PROFESSIONAL',
                style: TextStyle(fontSize: 5, letterSpacing: .5),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                height: 2,
                margin: const EdgeInsets.symmetric(vertical: 12),
                color: gold,
              ),
              for (var i = 0; i < 3; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Divider(height: 1),
                ),
              const Text('✓ ready to review', style: TextStyle(fontSize: 6)),
            ],
          ),
        ),
      );
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 230,
    height: 240,
    child: Stack(
      children: [
        Positioned(
          left: 8,
          top: 12,
          child: paper(context, 'CLIENT ASSESSMENT', -10),
        ),
        Positioned(
          left: 75,
          top: 30,
          child: paper(context, 'PERSONALISED PLAN', 9),
        ),
      ],
    ),
  );
}
