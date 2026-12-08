import 'package:flutter/material.dart';

import 'billing_api.dart';
import 'commercial_catalog.dart';
import 'workspace.dart';
import 'screens.dart';
import 'design.dart';
import 'report.dart' show openReport;
import 'website_business.dart' show rupees;

class CreditsSummary extends StatelessWidget {
  const CreditsSummary(this.workspace, {super.key, this.onOpen});
  final Workspace workspace;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Credits remaining',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text(
          '${workspace.get('entitlements/current')['credits'] ?? 0}',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const Text(
          '1 credit = 1 completed diet plan output. Editing and downloading an existing plan do not use another credit.',
        ),
        if (onOpen != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onOpen,
              child: const Text('View credits'),
            ),
          ),
      ],
    ),
  );
}

class CreditsScreen extends StatelessWidget {
  const CreditsScreen(this.workspace, {super.key, this.onSubscription});
  final Workspace workspace;
  final VoidCallback? onSubscription;
  @override
  Widget build(BuildContext context) => Screen([
    heading(
      context,
      'Credits',
      'Your available balance and completed plan outputs.',
    ),
    CreditsSummary(workspace),
    panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label(workspace.get('entitlements/current')['tier']).isEmpty
                ? 'No active subscription'
                : label(workspace.get('entitlements/current')['tier']),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Your balance is confirmed by your practice account. One credit is charged when a new output is completed. Failed or cancelled requests do not charge an output credit.',
          ),
          Text(
            '${workspace.list('usageEvents').where((e) => e['status'] == 'Completed' && (workspace.isOwner || e['actorId'] == workspace.uid)).length} completed outputs',
          ),
          if (workspace.isOwner)
            OutlinedButton(
              onPressed: onSubscription,
              child: const Text('Subscription & credit packs'),
            )
          else
            const Text('Your practice owner manages credit purchases.'),
        ],
      ),
    ),
    panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Completed outputs',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (workspace
              .list('usageEvents')
              .where(
                (e) =>
                    e['status'] == 'Completed' &&
                    (workspace.isOwner || e['actorId'] == workspace.uid),
              )
              .isEmpty)
            const Text('Your completed plan outputs will appear here.'),
          for (final entry
              in workspace
                  .list('usageEvents')
                  .where(
                    (e) =>
                        e['status'] == 'Completed' &&
                        (workspace.isOwner || e['actorId'] == workspace.uid),
                  ))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.description_outlined),
              title: Text(
                label(workspace.get('plans/${entry['planId']}')['name']).isEmpty
                    ? label(entry['planId'])
                    : label(workspace.get('plans/${entry['planId']}')['name']),
              ),
              subtitle: Text('${entry['model'] ?? ''} · ${entry['at'] ?? ''}'),
              trailing: Text(
                '${entry['credits'] ?? entry['creditCost'] ?? 0} credits',
              ),
              onTap: workspace.get('plans/${entry['planId']}').isEmpty
                  ? null
                  : () => openReport(
                      context,
                      workspace,
                      workspace.get('plans/${entry['planId']}'),
                    ),
            ),
        ],
      ),
    ),
  ]);
}

class CreditPackPicker extends StatelessWidget {
  const CreditPackPicker(this.workspace, {super.key});
  final Workspace workspace;
  @override
  Widget build(BuildContext context) => ResponsiveGrid(
    minWidth: 230,
    maxColumns: 2,
    children: [
      for (final p in creditPacks.values)
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '+${p.credits} credits',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                rupees(p.price),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text('${p.credits} additional outputs'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: workspace.isOwner
                    ? () => reviewBillingCheckout(
                        context,
                        workspace,
                        credits: p.credits,
                      )
                    : null,
                child: Text('Add ${p.credits} credits'),
              ),
            ],
          ),
        ),
    ],
  );
}
