import 'workspace.dart';
import 'business_data.dart';

Record progressFor(Workspace w, String clientId) {
  final checks =
      w.list('checkins').where((p) => p['clientId'] == clientId).toList()
        ..sort((a, b) => label(a['date']).compareTo(label(b['date'])));
  return {
    'last': checks.lastOrNull,
    'count': checks.length,
    'change': checks.length > 1
        ? (checks.last['weight'] as num) - (checks.first['weight'] as num)
        : null,
  };
}

class GeneratorStats {
  GeneratorStats(Workspace w, {String actor = '', String month = ''}) {
    clients = w
        .list('clients')
        .where((c) => actor.isEmpty || c['assignedGeneratorId'] == actor)
        .toList();
    final ids = clients.map((c) => c['id']).toSet();
    usage = Consumption(w.list('usageEvents'), actor: actor, month: month);
    generated = usage.records
        .where(
          (e) => e['status'] == 'Completed' && label(e['planId']).isNotEmpty,
        )
        .map((e) => e['planId'])
        .toSet()
        .length;
    checkins = w
        .list('checkins')
        .where(
          (p) =>
              ids.contains(p['clientId']) &&
              (month.isEmpty || label(p['date']).startsWith(month)),
        )
        .length;
  }
  late final List<Record> clients;
  late final Consumption usage;
  late final int generated, checkins;
}

Map<String, String> activeGenerators(Workspace w) => {
  w.workspaceId: businessPeople(w)[w.workspaceId] ?? 'Practice owner',
  for (final m in w.list('members'))
    if (m['active'] == true &&
        ['dietPlanGenerator', 'salesAssociate'].contains(m['role']))
      label(m['id']): label(m['name']),
};
Future<void> assignClientGenerator(
  Workspace w,
  String clientId,
  String generatorId,
) async {
  if (!w.isOwner) throw StateError('Only the owner can assign clients.');
  final client = w.get('clients/$clientId');
  if (client.isEmpty) throw StateError('Client not found.');
  if (generatorId.isNotEmpty && !activeGenerators(w).containsKey(generatorId)) {
    throw StateError('Choose an active diet plan generator.');
  }
  final value = {...client, 'assignedGeneratorId': generatorId};
  if (w.preview) {
    w.applyPreview({'clients/$clientId': value});
    return;
  }
  await w.action(
    {'clients/$clientId': value},
    w.revisions(),
    action: 'Assigned',
    entity: 'Client',
    title: label(client['name']),
  );
}
