import 'package:flutter/material.dart';

import 'workspace.dart';
import 'screens.dart';
import 'design.dart';
import 'studio.dart';
import 'website_business.dart';

class WebsitePlans extends StatefulWidget {
  const WebsitePlans(this.workspace, {super.key, this.onCreate});
  final Workspace workspace;
  final VoidCallback? onCreate;
  @override
  State<WebsitePlans> createState() => _WebsitePlansState();
}

class _WebsitePlansState extends State<WebsitePlans> {
  String status = 'All';
  @override
  Widget build(BuildContext context) {
    final w = widget.workspace, all = w.list('plans');
    final plans = all.reversed.where(
      (p) => status == 'All' || p['status'] == status,
    );
    return Screen([
      const Text(
        'FROM IDEA TO EVERYDAY',
        style: TextStyle(fontSize: 10, letterSpacing: 2),
      ),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 18,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          heading(
            context,
            'Diet plans',
            'Your drafts, published plans, and every revision in between.',
          ),
          FilledButton.icon(
            onPressed: widget.onCreate,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Create diet plan'),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final value in ['All', 'Draft', 'Published'])
            ChoiceChip(
              selected: status == value,
              label: Text(
                '$value  ${value == 'All' ? all.length : all.where((p) => p['status'] == value).length}',
              ),
              onSelected: (_) => setState(() => status = value),
            ),
        ],
      ),
      const SizedBox(height: 22),
      if (MediaQuery.sizeOf(context).width < 600) ...[
        if (plans.isEmpty)
          panel(
            const Text(
              'No plans here yet. Your next plan starts with a client.',
            ),
          ),
        for (final p in plans)
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  label(p['name']),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(label(w.get('clients/${p['clientId']}')['name'])),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusPill(label(p['status'])),
                    Text('v${p['version'] ?? 1} · ${p['days'] ?? ''} days'),
                    Text(label(p['model'])),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => openReport(context, w, p),
                  icon: const Icon(Icons.edit_document),
                  label: const Text('Open editor'),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => openIntake(
                        context,
                        w,
                        label(p['clientId']),
                        revisionPlan: p,
                      ),
                      child: const Text('Revise plan'),
                    ),
                    TextButton(
                      onPressed: () =>
                          openClient(context, w, label(p['clientId']), tab: 4),
                      child: const Text('History'),
                    ),
                    if (w.isOwner)
                      TextButton(
                        onPressed: () => trash(context, w, 'plans', p),
                        child: const Text('Move to trash'),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ] else
        panel(
          websiteTable(
            ['PLAN', 'CLIENT', 'PLAN TIER', 'STATUS', 'CREATED', 'ACTIONS'],
            [
              for (final p in plans)
                [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label(p['name']),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${p['days']} days · v${p['version']} · ${p['calories']} kcal / day',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  cell(w.get('clients/${p['clientId']}')['name']),
                  cell(p['model']),
                  StatusPill(label(p['status'])),
                  cell(p['created']),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => openReport(context, w, p),
                        child: const Text('Open'),
                      ),
                      TextButton(
                        onPressed: () => openIntake(
                          context,
                          w,
                          label(p['clientId']),
                          revisionPlan: p,
                        ),
                        child: const Text('Revise plan'),
                      ),
                      TextButton(
                        onPressed: () => openClient(
                          context,
                          w,
                          label(p['clientId']),
                          tab: 4,
                        ),
                        child: const Text('History'),
                      ),
                      if (w.isOwner)
                        TextButton(
                          onPressed: () => trash(context, w, 'plans', p),
                          child: const Text('Move to trash'),
                        ),
                    ],
                  ),
                ],
            ],
            empty: 'No plans here yet. Your next plan starts with a client.',
          ),
        ),
    ]);
  }
}
