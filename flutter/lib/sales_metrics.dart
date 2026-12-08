import 'workspace.dart';

const salesStages = [
  'New',
  'Contacted',
  'Qualified',
  'Proposal',
  'Won',
  'Lost',
];
const openStages = ['New', 'Contacted', 'Qualified', 'Proposal'];
String businessDate([DateTime? date]) =>
    (date ?? DateTime.now()).toIso8601String().split('T').first;
String businessMonth([DateTime? date]) => businessDate(date).substring(0, 7);
bool validBusinessDate(String value) =>
    RegExp(r'^20\d{2}-\d{2}-\d{2}$').hasMatch(value) &&
    DateTime.tryParse(value)?.toIso8601String().split('T').first == value;
bool validBusinessMonth(String value) =>
    RegExp(r'^20\d{2}-(0[1-9]|1[0-2])$').hasMatch(value);
int minorAmount(Record row, String key) => (row[key] as num?)?.toInt() ?? 0;

/// Money is stored as integer paise, never a floating point running total.
int? parseMoney(Object? value) {
  final text = label(value).trim();
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  final result =
      int.parse(parts.first) * 100 +
      int.parse(parts.length == 1 ? '0' : parts.last.padRight(2, '0'));
  return result <= 100000000000 ? result : null;
}

String moneyInput(int paise) =>
    '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';
String money(int paise) => 'INR ${moneyInput(paise)}';
bool overdue(Record task, String today) =>
    task['status'] != 'Done' &&
    label(task['dueOn']).isNotEmpty &&
    label(task['dueOn']).compareTo(today) < 0;

class SalesStats {
  SalesStats({
    required List<Record> leads,
    required List<Record> tasks,
    required List<Record> payments,
    required String month,
    String? employeeId,
    String? today,
  }) {
    final date = today ?? businessDate();
    final assigned = leads.where(
      (r) => employeeId == null || r['assignedTo'] == employeeId,
    );
    final closed = leads.where(
      (r) =>
          label(r['closedOn']).startsWith(month) &&
          (employeeId == null || r['closedBy'] == employeeId),
    );
    final won = closed.where((r) => r['stage'] == 'Won');
    wins = won.length;
    wonValue = won.fold(0, (sum, r) => sum + minorAmount(r, 'valueMinor'));
    final lost = closed.where((r) => r['stage'] == 'Lost').length;
    conversion = wins + lost == 0 ? 0 : wins / (wins + lost);
    open = assigned.where((r) => openStages.contains(r['stage'])).length;
    pipelineValue = assigned
        .where((r) => openStages.contains(r['stage']))
        .fold(0, (sum, r) => sum + minorAmount(r, 'valueMinor'));
    overdueLeads = assigned
        .where(
          (r) =>
              openStages.contains(r['stage']) &&
              label(r['nextFollowUp']).isNotEmpty &&
              label(r['nextFollowUp']).compareTo(date) < 0,
        )
        .length;
    final personalTasks = tasks.where(
      (r) => employeeId == null || r['assignedTo'] == employeeId,
    );
    overdueTasks = personalTasks.where((r) => overdue(r, date)).length;
    completedTasks = tasks
        .where((r) => employeeId == null || r['completedBy'] == employeeId)
        .where(
          (r) =>
              r['status'] == 'Done' &&
              label(r['completedOn']).startsWith(month),
        )
        .length;
    collected = payments
        .where(
          (r) =>
              r['status'] == 'Recorded' &&
              label(r['paidOn']).startsWith(month) &&
              (employeeId == null || r['assignedTo'] == employeeId),
        )
        .fold(0, (sum, r) => sum + minorAmount(r, 'amountMinor'));
  }
  late final int wins,
      wonValue,
      open,
      pipelineValue,
      overdueLeads,
      overdueTasks,
      completedTasks,
      collected;
  late final double conversion;
}

class ClinicalActivityStats {
  ClinicalActivityStats(List<Record> events, String employeeId, String month) {
    final selected = events.where((event) {
      final at = event['at'];
      return event['actorId'] == employeeId &&
          at is num &&
          at.isFinite &&
          at.abs() <= 8640000000000000 &&
          businessMonth(DateTime.fromMillisecondsSinceEpoch(at.toInt())) ==
              month;
    }).toList();
    total = selected.length;
    clientCreates = selected
        .where(
          (e) =>
              label(e['entity']).toLowerCase() == 'client' &&
              e['action'] == 'Created',
        )
        .length;
    clientUpdates = selected
        .where(
          (e) =>
              label(e['entity']).toLowerCase() == 'client' &&
              e['action'] == 'Updated',
        )
        .length;
    questionnaires = selected
        .where((e) => e['entity'] == 'Questionnaire' && e['action'] == 'Saved')
        .length;
    publishedPlans = selected
        .where((e) => e['entity'] == 'Report' && e['action'] == 'Published')
        .length;
    checkins = selected
        .where(
          (e) =>
              const ['Check-in', 'checkin'].contains(e['entity']) &&
              const ['Created', 'Updated'].contains(e['action']),
        )
        .length;
    selected.sort((a, b) => (b['at'] as num).compareTo(a['at'] as num));
    lastAt = selected.isEmpty ? null : selected.first['at'];
  }
  late final int total,
      clientCreates,
      clientUpdates,
      questionnaires,
      publishedPlans,
      checkins;
  late final Object? lastAt;
}
