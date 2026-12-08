import 'dart:convert';
import 'package:dietograms/workspace.dart';
import 'package:dietograms/plan_template.dart';
import 'package:dietograms/commercial_catalog.dart';

const sampleTiers = subscriptionPlans;
void sampleSubscription(Workspace w, String tier) {
  if (!w.preview || !w.isOwner) {
    throw StateError('Sample subscriptions are owner-only preview actions.');
  }
  final plan = subscriptionPlans[tier];
  if (plan == null) throw StateError('Choose a valid sample tier.');
  final id = newId('DEMO-INV');
  w.applyPreview({
    'entitlements/current': {
      'tier': tier,
      'credits': plan.credits,
      'sample': true,
      'status': 'Active',
    },
    'invoices/$id': {
      'id': id,
      'date': DateTime.now().toIso8601String().split('T').first,
      'description': '$tier sample subscription',
      'amount': plan.price,
      'status': 'Paid',
      'demo': true,
    },
  });
}

void sampleTopUp(Workspace w, {int pack = 10}) {
  final purchase = creditPacks[pack];
  if (purchase == null) {
    throw StateError('Choose the 10-credit or 50-credit pack.');
  }
  if (!w.preview || !w.isOwner) {
    throw StateError('Sample purchases require the owner preview.');
  }
  final current = w.get('entitlements/current');
  if (!subscriptionPlans.containsKey(current['tier'])) {
    throw StateError('Choose a sample subscription first.');
  }
  final id = newId('DEMO-INV');
  w.applyPreview({
    'entitlements/current': {
      ...current,
      'credits': (current['credits'] as num? ?? 0) + purchase.credits,
    },
    'invoices/$id': {
      'id': id,
      'date': DateTime.now().toIso8601String().split('T').first,
      'description': 'Sample ${purchase.credits}-credit top-up',
      'amount': purchase.price,
      'status': 'Paid',
      'demo': true,
    },
  });
}

Record samplePlan(
  Workspace w, {
  required String clientId,
  required String actorId,
}) {
  if (!w.preview) {
    throw StateError('Sample generation is only available in preview.');
  }
  if (!w.isOwner && actorId != w.uid) {
    throw StateError('Only your own usage can be simulated.');
  }
  final current = w.get('entitlements/current'),
      tier = label(w.get('entitlements/current')['tier']);
  final config = subscriptionPlans[tier];
  if (config == null) throw StateError('Choose a sample subscription first.');
  final balance = (current['credits'] as num? ?? 0).toInt();
  if (balance < config.cost) {
    throw StateError('Sample credits are too low. Test a top-up first.');
  }
  if (w.get('clients/$clientId').isEmpty ||
      !(actorId == w.workspaceId ||
          w.get('members/$actorId')['active'] == true)) {
    throw StateError('Choose a sample client and associate.');
  }
  final template = w.list('plans').firstOrNull;
  if (template == null) throw StateError('Sample plan template is missing.');
  final id = newId('DEMO-PLAN'), at = DateTime.now().toUtc().toIso8601String();
  final p = record(jsonDecode(jsonEncode(template)))
    ..addAll({
      'id': id,
      'clientId': clientId,
      'model': tier,
      'cost': config.cost,
      'version': 1,
      'status': 'Draft',
      'created': at.split('T').first,
      'name': 'Example · $tier workflow test',
    });
  for (final key in [
    'published',
    'parentId',
    'rootPlanId',
    'documentHtml',
    'documentPages',
  ]) {
    p.remove(key);
  }
  final (input, output) = switch (tier) {
    'Pro' => (6800, 3200),
    'Plus' => (9400, 4600),
    _ => (4200, 1800),
  };
  final event = newId('DEMO-USAGE');
  w.applyPreview({
    'plans/$id': applyPlanTemplate(p, w.get('clients/$clientId')),
    'entitlements/current': {...current, 'credits': balance - config.cost},
    'usageEvents/$event': {
      'id': event,
      'generationId': 'GEN-$id',
      'planId': id,
      'actorId': actorId,
      'model': tier,
      'providerModel': 'Simulated $tier model',
      'inputTokens': input,
      'outputTokens': output,
      'cachedInputTokens': 0,
      'credits': config.cost,
      'status': 'Completed',
      'at': at,
      'demo': true,
    },
  });
  return applyPlanTemplate(p, w.get('clients/$clientId'));
}
