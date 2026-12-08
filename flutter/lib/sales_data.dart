import 'package:flutter/foundation.dart';

import 'workspace.dart';
import 'sales_metrics.dart';

class SalesService {
  SalesService(this.workspace) : _expected = workspace.revisions();
  final Map<String, int> _expected;
  final Workspace workspace;
  Map<String, String> get people => {
    workspace.workspaceId: 'Practice owner',
    for (final m in workspace.list('members')) label(m['id']): label(m['name']),
    for (final e in workspace.list('employees'))
      label(e['id']): label(e['name']),
    if (!workspace.isOwner)
      workspace.uid:
          label(workspace.get('employees/${workspace.uid}')['name']).isEmpty
          ? 'My account'
          : label(workspace.get('employees/${workspace.uid}')['name']),
  };
  Map<String, String> get assignees => workspace.isOwner
      ? {
          workspace.workspaceId: 'Practice owner',
          for (final m in workspace.list('members'))
            if (m['active'] == true)
              label(m['id']): people[label(m['id'])] ?? label(m['name']),
        }
      : {workspace.uid: people[workspace.uid] ?? 'My account'};
  void fresh(String collection, Record row) {
    if (!mapEquals(workspace.get('$collection/${row['id']}'), row)) {
      throw StateError('This record changed. Reopen it before saving.');
    }
  }

  void ownerOnly() {
    if (!workspace.isOwner) throw StateError('Only the owner can do this.');
  }

  void assignment(String uid) {
    if (!assignees.containsKey(uid)) {
      throw StateError('Choose an active team member.');
    }
  }

  void ownRecord(Record row) {
    if (!workspace.isOwner && row['assignedTo'] != workspace.uid) {
      throw StateError('This record is assigned to another employee.');
    }
  }

  void text(String value, int max, {bool optional = false}) {
    if ((!optional && value.trim().isEmpty) || value.length > max) {
      throw StateError('Check the required fields and text length.');
    }
  }

  int amount(Object? value, {bool positive = false}) {
    final result = parseMoney(value);
    if (result == null || (positive && result <= 0)) {
      throw StateError('Enter an INR amount with at most two decimal places.');
    }
    return result;
  }

  Future<void> saveLead(Record values, [Record? existing]) {
    ownerOnly();
    final id = label(existing?['id'] ?? newId('LEAD'));
    final assigned = label(values['assignedTo']);
    if (existing?['stage'] == 'Lost' && existing?['assignedTo'] != assigned) {
      throw StateError('Reopen this opportunity before reassigning it.');
    }
    if (existing != null) {
      ownRecord(existing);
      fresh('salesLeads', existing);
    }
    if (existing == null || existing['assignedTo'] != assigned) {
      assignment(assigned);
    }
    if (!workspace.isOwner && assigned != workspace.uid) {
      throw StateError('You can only assign sales to yourself.');
    }
    text(label(values['title']), 200);
    text(label(values['contactName']), 200);
    text(label(values['email']), 254, optional: true);
    text(label(values['phone']), 40, optional: true);
    text(label(values['notes']), 2000, optional: true);
    final followUp = label(values['nextFollowUp']);
    if (followUp.isNotEmpty && !validBusinessDate(followUp)) {
      throw StateError('Use a valid follow-up date.');
    }
    final value = amount(values['value']);
    final next = <String, dynamic>{
      'id': id,
      'title': label(values['title']).trim(),
      'contactName': label(values['contactName']).trim(),
      'email': label(values['email']).trim(),
      'phone': label(values['phone']).trim(),
      'clientId': label(values['clientId']),
      'source': label(values['source']),
      'assignedTo': assigned,
      'valueMinor': value,
      'currency': 'INR',
      'stage': existing?['stage'] ?? 'New',
      'nextFollowUp': followUp,
      'notes': label(values['notes']).trim(),
      'closedBy': existing?['closedBy'] ?? '',
      'closedOn': existing?['closedOn'] ?? '',
      'lostReason': existing?['lostReason'] ?? '',
      'receivedMinor': existing?['receivedMinor'] ?? 0,
      'lastPaymentId': existing?['lastPaymentId'] ?? '',
    };
    if (existing?['stage'] == 'Won') {
      throw StateError(
        'Closed sales keep their original value, owner and closure details.',
      );
    }
    return workspace.action(
      {'salesLeads/$id': next},
      _expected,
      action: existing == null ? 'Created lead' : 'Updated lead',
      entity: 'Sales',
      title: next['title'],
      details: {'recordId': id, 'assignedTo': assigned},
    );
  }

  Future<void> moveStage(
    Record lead,
    String stage, {
    String reason = '',
    String? closerUid,
  }) {
    ownerOnly();
    ownRecord(lead);
    fresh('salesLeads', lead);
    if (!salesStages.contains(stage) || lead['stage'] == 'Won') {
      throw StateError('Closed sales cannot be moved.');
    }
    if (stage == lead['stage']) {
      throw StateError('This lead is already in that stage.');
    }
    if (stage == 'Lost') text(reason, 1000);
    if (stage == 'Won' || stage == 'Lost') {
      assignment(closerUid ?? label(lead['assignedTo']));
    }
    final next = {
      ...lead,
      'stage': stage,
      'closedBy': stage == 'Won' || stage == 'Lost'
          ? (closerUid ?? label(lead['assignedTo']))
          : '',
      'closedOn': stage == 'Won' || stage == 'Lost' ? businessDate() : '',
      'lostReason': stage == 'Lost' ? reason.trim() : '',
    };
    return workspace.action(
      {'salesLeads/${lead['id']}': next},
      _expected,
      action: stage == 'Won' ? 'Closed sale' : 'Changed sales stage',
      entity: 'Sales',
      title: label(lead['title']),
      details: {
        'recordId': lead['id'],
        'from': lead['stage'],
        'to': stage,
        'assignedTo': lead['assignedTo'],
      },
    );
  }

  Future<void> archiveLead(Record lead) {
    ownerOnly();
    fresh('salesLeads', lead);
    if (lead['stage'] == 'Won') {
      throw StateError('Won sales are retained for reporting.');
    }
    return workspace.action(
      {
        'salesLeads/${lead['id']}': null,
        for (final task in workspace.list('salesTasks'))
          if (task['leadId'] == lead['id']) 'salesTasks/${task['id']}': null,
      },
      _expected,
      action: 'Archived lead',
      entity: 'Sales',
      title: label(lead['title']),
      details: {'recordId': lead['id']},
    );
  }

  Future<void> saveTask(Record values, [Record? existing]) {
    ownerOnly();
    if (existing != null) {
      ownRecord(existing);
      fresh('salesTasks', existing);
    }
    final assigned = label(values['assignedTo']);
    if (existing?['status'] == 'Done' && existing?['assignedTo'] != assigned) {
      throw StateError('Reopen a completed follow-up before reassigning it.');
    }
    if (existing == null || existing['assignedTo'] != assigned) {
      assignment(assigned);
    }
    if (!workspace.isOwner && assigned != workspace.uid) {
      throw StateError('Choose your own account.');
    }
    text(label(values['title']), 200);
    if (!validBusinessDate(label(values['dueOn']))) {
      throw StateError('Enter a valid due date.');
    }
    final leadId = label(values['leadId']);
    if (leadId.isNotEmpty &&
        workspace.get('salesLeads/$leadId')['assignedTo'] != assigned) {
      throw StateError(
        'Assign the opportunity and its follow-up to the same employee.',
      );
    }
    final id = label(existing?['id'] ?? newId('TASK'));
    final next = {
      'id': id,
      'title': label(values['title']).trim(),
      'assignedTo': assigned,
      'leadId': label(values['leadId']),
      'dueOn': label(values['dueOn']),
      'priority': values['priority'] ?? 'Normal',
      'status': existing?['status'] ?? 'Open',
      'completedBy': existing?['completedBy'] ?? '',
      'completedOn': existing?['completedOn'] ?? '',
    };
    return workspace.action(
      {'salesTasks/$id': next},
      _expected,
      action: existing == null ? 'Created follow-up' : 'Updated follow-up',
      entity: 'Sales task',
      title: label(values['title']),
      details: {'recordId': id, 'assignedTo': assigned},
    );
  }

  Future<void> completeTask(Record task) {
    ownerOnly();
    ownRecord(task);
    fresh('salesTasks', task);
    final done = task['status'] != 'Done';
    return workspace.action(
      {
        'salesTasks/${task['id']}': {
          ...task,
          'status': done ? 'Done' : 'Open',
          'completedBy': done ? workspace.uid : '',
          'completedOn': done ? businessDate() : '',
        },
      },
      _expected,
      action: done ? 'Completed follow-up' : 'Reopened follow-up',
      entity: 'Sales task',
      title: label(task['title']),
      details: {'recordId': task['id']},
    );
  }

  Future<void> saveEmployee(Record values) {
    ownerOnly();
    final id = label(values['accountId']);
    assignment(id);
    text(label(values['name']), 120);
    text(label(values['jobTitle']), 120);
    text(label(values['manager']), 120, optional: true);
    text(label(values['phone']), 40, optional: true);
    text(label(values['email']), 254, optional: true);
    if (!validBusinessDate(label(values['startOn']))) {
      throw StateError('Enter a valid start date.');
    }
    final next = {
      'id': id,
      'name': label(values['name']).trim(),
      'jobTitle': label(values['jobTitle']),
      'manager': label(values['manager']),
      'email': label(values['email']),
      'phone': label(values['phone']),
      'startOn': values['startOn'],
      'status': values['status'] ?? 'Active',
      'clientIds': workspace.get('employees/$id')['clientIds'] ?? <String>[],
    };
    return workspace.action(
      {'employees/$id': next},
      _expected,
      action: 'Updated employee profile',
      entity: 'Employee',
      title: label(values['name']),
      details: {'recordId': id},
    );
  }

  Future<void> assignClients(Record employee, List<String> clientIds) {
    ownerOnly();
    fresh('employees', employee);
    if (clientIds.length > 200 ||
        clientIds.toSet().length != clientIds.length ||
        clientIds.any((id) => workspace.get('clients/$id').isEmpty)) {
      throw StateError('Choose up to 200 existing clients.');
    }
    return workspace.action(
      {
        'employees/${employee['id']}': {...employee, 'clientIds': clientIds},
      },
      _expected,
      action: 'Assigned clients',
      entity: 'Employee',
      title: label(employee['name']),
      details: {'recordId': employee['id']},
    );
  }

  Future<void> saveTarget(Record values) {
    ownerOnly();
    final uid = label(values['assignedTo']);
    assignment(uid);
    final month = label(values['month']);
    if (!validBusinessMonth(month)) {
      throw StateError('Enter a valid target month.');
    }
    final wins = num.tryParse(label(values['wins']));
    if (wins == null ||
        !wins.isFinite ||
        wins < 0 ||
        wins > 10000 ||
        wins != wins.truncate()) {
      throw StateError('Enter a whole sales target.');
    }
    final id = '${uid}_$month';
    return workspace.action(
      {
        'salesTargets/$id': {
          'id': id,
          'assignedTo': uid,
          'month': month,
          'wins': wins.toInt(),
          'amountMinor': amount(values['amount']),
          'currency': 'INR',
        },
      },
      _expected,
      action: 'Set monthly target',
      entity: 'Employee target',
      title: '${people[uid] ?? uid} · $month',
      details: {'recordId': id},
    );
  }

  Future<void> recordPayment(Record lead, Record values) {
    ownerOnly();
    fresh('salesLeads', lead);
    if (lead['stage'] != 'Won') {
      throw StateError('Record payments against a won sale.');
    }
    final value = amount(values['amount'], positive: true);
    final received = minorAmount(lead, 'receivedMinor') + value;
    if (received > minorAmount(lead, 'valueMinor')) {
      throw StateError('This payment exceeds the outstanding amount.');
    }
    text(label(values['reference']), 200);
    if (!validBusinessDate(label(values['paidOn']))) {
      throw StateError('Enter a valid payment date.');
    }
    final id = newId('PAYMENT');
    return workspace.action(
      {
        'salesPayments/$id': {
          'id': id,
          'leadId': lead['id'],
          'assignedTo': lead['closedBy'],
          'amountMinor': value,
          'paidOn': values['paidOn'],
          'reference': label(values['reference']),
          'status': 'Recorded',
          'currency': 'INR',
        },
        'salesLeads/${lead['id']}': {
          ...lead,
          'receivedMinor': received,
          'lastPaymentId': id,
        },
      },
      _expected,
      action: 'Recorded payment',
      entity: 'Sales payment',
      title: label(lead['title']),
      details: {'recordId': id, 'leadId': lead['id']},
    );
  }

  Future<void> voidPayment(Record payment) {
    ownerOnly();
    fresh('salesPayments', payment);
    if (payment['status'] != 'Recorded') {
      throw StateError('This payment is already voided.');
    }
    final lead = workspace.get('salesLeads/${payment['leadId']}');
    final received =
        minorAmount(lead, 'receivedMinor') -
        minorAmount(payment, 'amountMinor');
    if (lead.isEmpty || received < 0) {
      throw StateError('Reopen the sale and check its payment balance.');
    }
    return workspace.action(
      {
        'salesPayments/${payment['id']}': {...payment, 'status': 'Voided'},
        'salesLeads/${lead['id']}': {
          ...lead,
          'receivedMinor': received,
          'lastPaymentId': payment['id'],
        },
      },
      _expected,
      action: 'Voided payment',
      entity: 'Sales payment',
      title: label(lead['title']),
      details: {'recordId': payment['id'], 'leadId': lead['id']},
    );
  }
}
