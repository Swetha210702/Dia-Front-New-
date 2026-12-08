import 'package:dietograms/plan_template.dart';

import 'dart:convert';

import 'dart:io';

import 'package:dietograms/workspace.dart';

Future<void> seedWebsitePreview(Workspace w) async {
  if (!w.preview) throw StateError('Sample records require preview mode.');
  final s = record(
    jsonDecode(await File('test/fixtures/website-preview.json').readAsString()),
  );
  final rows = <String, Record>{
    'settings/profile': {
      'profile': s['profile'],
      'setup': {},
      'setupStep': 3,
      'onboarded': true,
      'tourDone': true,
    },
    'entitlements/current': {'credits': 0},
    for (final c in [
      'clients',
      'plans',
      'salesLeads',
      'salesTasks',
      'salesPayments',
      'usageEvents',
    ])
      for (final item in (s[c] as List? ?? []))
        '$c/${item['id']}': record(item),
    for (final p in (s['progress'] as List? ?? []))
      'checkins/${p['id']}': record(p),
    for (final m in (s['teamMembers'] as List? ?? []))
      if (m['role'] != 'owner') 'members/${m['id']}': record(m),
  };
  for (final key in rows.keys.where((k) => k.startsWith('plans/')).toList()) {
    final p = rows[key]!;
    rows[key] = applyPlanTemplate(p, rows['clients/${p['clientId']}'] ?? {});
  }
  w.applyPreview(rows);
}
