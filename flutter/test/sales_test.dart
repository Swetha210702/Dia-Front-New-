import 'package:dietograms/sales.dart';
import 'package:dietograms/sales_data.dart';
import 'package:dietograms/sales_metrics.dart';
import 'package:dietograms/design.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class SalesMemory extends Workspace {
  SalesMemory({this.sales = false}) : super.preview(salesAssociate: sales) {
    put('members/sales-1', {
      'id': 'sales-1',
      'name': 'Associate One',
      'role': 'salesAssociate',
      'active': true,
    });
  }
  final bool sales;
  @override
  String get uid => sales ? 'sales-1' : 'owner-1';
  @override
  String get workspaceId => 'owner-1';
  final rows = <String, Record>{};
  final versions = <String, int>{};
  void put(String path, Record row) {
    rows[path] = {...row};
    versions[path] = (versions[path] ?? 0) + 1;
  }

  @override
  Record get(String path) => {...?rows[path]};
  @override
  List<Record> list(String collection) => rows.entries
      .where((e) => e.key.startsWith('$collection/'))
      .map((e) => {...e.value})
      .toList();
  @override
  Map<String, int> revisions() => {...versions};
  @override
  Future<void> save(
    Map<String, Record?> changes,
    Map<String, int> expected,
  ) async {
    for (final path in changes.keys) {
      if ((versions[path] ?? 0) != (expected[path] ?? 0)) {
        throw StateError('This record changed on another device.');
      }
    }
    for (final entry in changes.entries) {
      if (entry.value == null) {
        rows.remove(entry.key);
        versions[entry.key] = (versions[entry.key] ?? 0) + 1;
      } else {
        put(entry.key, entry.value!);
      }
    }
    notifyListeners();
  }
}

Record leadInput(String uid) => {
  'title': 'Nutrition programme',
  'contactName': 'New Customer',
  'email': 'customer@example.invalid',
  'phone': '9000000000',
  'clientId': '',
  'source': 'Website',
  'assignedTo': uid,
  'value': '1000.00',
  'nextFollowUp': '2026-11-23',
  'notes': '',
};
Future<Record> newLead(SalesMemory w) async {
  await SalesService(w).saveLead(leadInput(w.uid));
  return w.list('salesLeads').single;
}

void main() {
  test('money uses exact paise and rejects invalid or excessive precision', () {
    expect(parseMoney('0.10'), 10);
    expect(parseMoney('123.45'), 12345);
    expect(parseMoney('1000'), 100000);
    for (final value in [
      'NaN',
      'Infinity',
      '-1',
      '1.001',
      '1e3',
      '1000000001',
    ]) {
      expect(parseMoney(value), isNull);
    }
    expect(moneyInput(12345), '123.45');
    expect(validBusinessDate('2026-02-30'), isFalse);
    expect(validBusinessMonth('2026-13'), isFalse);
  });
  test(
    'lead creation, stage changes and closure record actor and history',
    () async {
      final w = SalesMemory();
      addTearDown(w.dispose);
      await SalesService(w).saveLead(leadInput('sales-1'));
      final row = w.list('salesLeads').single;
      await SalesService(w).moveStage(row, 'Qualified');
      await SalesService(w).moveStage(w.get('salesLeads/${row['id']}'), 'Won');
      final won = w.get('salesLeads/${row['id']}');
      expect(won['closedBy'], 'sales-1');
      expect(won['stage'], 'Won');
      expect(won['receivedMinor'], 0);
      expect(w.list('activity').last['actorId'], 'owner-1');
      expect(w.list('activity').last['action'], 'Closed sale');
      expect(
        () => SalesService(w).moveStage(won, 'Lost', reason: 'Correction'),
        throwsStateError,
      );
      expect(
        () => SalesService(w).saveLead(leadInput(w.uid), won),
        throwsStateError,
      );
    },
  );
  test(
    'stale form values and target snapshots cannot overwrite a new save',
    () async {
      final w = SalesMemory();
      addTearDown(w.dispose);
      final original = await newLead(w), editor = SalesService(w);
      await SalesService(w).saveLead({
        ...leadInput(w.uid),
        'title': 'Another device changed this',
      }, original);
      expect(
        () => editor.saveLead(leadInput(w.uid), original),
        throwsStateError,
      );
      final staleTarget = SalesService(w);
      await SalesService(w).saveTarget({
        'assignedTo': w.uid,
        'month': '2026-11',
        'wins': 5,
        'amount': '500.00',
      });
      await expectLater(
        staleTarget.saveTarget({
          'assignedTo': w.uid,
          'month': '2026-11',
          'wins': 1,
          'amount': '1.00',
        }),
        throwsStateError,
      );
    },
  );
  test(
    'associates cannot assign another employee or change employee targets',
    () async {
      final w = SalesMemory(sales: true);
      addTearDown(w.dispose);
      expect(
        () => SalesService(w).saveLead(leadInput('owner-1')),
        throwsStateError,
      );
      expect(
        () => SalesService(w).saveTarget({
          'assignedTo': w.uid,
          'month': '2026-11',
          'wins': 1,
          'amount': '100',
        }),
        throwsStateError,
      );
      expect(() => SalesService(w).saveEmployee({}), throwsStateError);
      expect(() => SalesService(w).recordPayment({}, {}), throwsStateError);
    },
  );
  test(
    'follow-ups complete, reopen and reject links to another employee',
    () async {
      final w = SalesMemory();
      addTearDown(w.dispose);
      final lead = await newLead(w);
      await SalesService(w).saveTask({
        'title': 'Call customer',
        'assignedTo': w.uid,
        'leadId': lead['id'],
        'dueOn': '2026-11-23',
        'priority': 'High',
      });
      var task = w.list('salesTasks').single;
      await SalesService(w).completeTask(task);
      task = w.list('salesTasks').single;
      expect(task['completedBy'], w.uid);
      expect(task['status'], 'Done');
      await SalesService(w).completeTask(task);
      expect(w.list('salesTasks').single['completedOn'], '');
      w.put('salesLeads/OTHER', {
        ...lead,
        'id': 'OTHER',
        'assignedTo': 'sales-1',
      });
      expect(
        () => SalesService(w).saveTask({
          'title': 'Invalid',
          'assignedTo': w.uid,
          'leadId': 'OTHER',
          'dueOn': '2026-11-23',
        }),
        throwsStateError,
      );
    },
  );
  test(
    'owner records partial payments, voids once and preserves sale value',
    () async {
      final w = SalesMemory();
      addTearDown(w.dispose);
      final lead = await newLead(w);
      await SalesService(w).moveStage(lead, 'Won');
      var won = w.get('salesLeads/${lead['id']}');
      await SalesService(w).recordPayment(won, {
        'amount': '123.45',
        'paidOn': '2026-11-22',
        'reference': 'Receipt A',
      });
      won = w.get('salesLeads/${lead['id']}');
      expect(won['receivedMinor'], 12345);
      expect(won['valueMinor'], 100000);
      final payment = w.list('salesPayments').single;
      expect(won['lastPaymentId'], payment['id']);
      expect(
        () => SalesService(w).recordPayment(won, {
          'amount': '999.00',
          'paidOn': '2026-11-22',
          'reference': 'Too much',
        }),
        throwsStateError,
      );
      await SalesService(w).voidPayment(payment);
      expect(w.get('salesLeads/${lead['id']}')['receivedMinor'], 0);
      expect(w.list('salesPayments').single['status'], 'Voided');
      expect(
        () => SalesService(w).voidPayment(w.list('salesPayments').single),
        throwsStateError,
      );
    },
  );
  test(
    'owner archives open opportunities and linked tasks, won history stays',
    () async {
      final w = SalesMemory();
      addTearDown(w.dispose);
      final lead = await newLead(w);
      await SalesService(w).saveTask({
        'title': 'Call',
        'assignedTo': w.uid,
        'leadId': lead['id'],
        'dueOn': '2026-11-23',
      });
      await SalesService(w).archiveLead(lead);
      expect(w.list('salesLeads'), isEmpty);
      expect(w.list('salesTasks'), isEmpty);
      final other = await newLead(w);
      await SalesService(w).moveStage(other, 'Won');
      expect(
        () => SalesService(w).archiveLead(w.get('salesLeads/${other['id']}')),
        throwsStateError,
      );
    },
  );
  test('monthly reporting separates actual closer, open pipeline and payment month', () {
    final stats = SalesStats(
      leads: [
        {
          'stage': 'Won',
          'assignedTo': 'sales',
          'closedBy': 'sales',
          'closedOn': '2026-11-10',
          'valueMinor': 10000,
        },
        {
          'stage': 'Won',
          'assignedTo': 'sales',
          'closedBy': 'owner',
          'closedOn': '2026-11-11',
          'valueMinor': 20000,
        },
        {
          'stage': 'Won',
          'assignedTo': 'sales',
          'closedBy': 'sales',
          'closedOn': '2026-10-11',
          'valueMinor': 50000,
        },
        {
          'stage': 'Lost',
          'assignedTo': 'sales',
          'closedBy': 'sales',
          'closedOn': '2026-11-12',
          'valueMinor': 30000,
        },
        {
          'stage': 'Proposal',
          'assignedTo': 'sales',
          'nextFollowUp': '2026-11-01',
          'valueMinor': 40000,
        },
      ],
      tasks: [
        {'assignedTo': 'sales', 'status': 'Open', 'dueOn': '2026-11-01'},
      ],
      payments: [
        {
          'status': 'Recorded',
          'paidOn': '2026-11-03',
          'assignedTo': 'sales',
          'amountMinor': 5000,
        },
        {
          'status': 'Voided',
          'paidOn': '2026-11-03',
          'assignedTo': 'sales',
          'amountMinor': 6000,
        },
        {
          'status': 'Recorded',
          'paidOn': '2026-10-03',
          'assignedTo': 'sales',
          'amountMinor': 7000,
        },
      ],
      month: '2026-11',
      employeeId: 'sales',
      today: '2026-11-22',
    );
    expect(stats.wins, 1);
    expect(stats.wonValue, 10000);
    expect(stats.conversion, .5);
    expect(stats.pipelineValue, 40000);
    expect(stats.collected, 5000);
    expect(stats.overdueTasks + stats.overdueLeads, 2);
  });

  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('sales and employee pages adapt at $width', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final sales in [false, true]) {
        final w = SalesMemory(sales: sales);
        addTearDown(w.dispose);
        if (!sales) await newLead(w);
        w.put('employees/${w.uid}', {
          'id': w.uid,
          'name': 'Employee with a longer name',
          'jobTitle': 'Sales associate',
          'manager': 'Practice owner',
          'startOn': '2026-11-01',
          'status': 'Active',
          'email': 'employee@example.invalid',
        });
        for (final page in <Widget>[
          SalesWorkspace(w),
          EmployeePortal(w),
          SalesSummary(w),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: practiceTheme(sales ? Brightness.dark : Brightness.light),
              home: Scaffold(
                body: page is SalesSummary ? ListView(children: [page]) : page,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$page at $width');
        }
      }
    });
  }
  testWidgets(
    'owner UI can add and close a sale then record and void payment',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = SalesMemory();
      addTearDown(w.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: w,
              builder: (_, _) => SalesWorkspace(w),
            ),
          ),
        ),
      );
      await tester.tap(find.text('New lead'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Opportunity *'),
        'Programme sale',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contact name *'),
        'Customer',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Deal value (INR) *'),
        '1000.00',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(w.list('salesLeads').single['stage'], 'New');
      await tester.tap(find.byTooltip('Change stage'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Won'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(w.list('salesLeads').single['stage'], 'Won');
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount received (INR) *'),
        '100.00',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Receipt or payment reference *'),
        'Receipt 1',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(w.list('salesPayments').single['amountMinor'], 10000);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payments'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Void payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Void payment').last);
      await tester.pumpAndSettle();
      expect(w.list('salesPayments').single['status'], 'Voided');
      expect(w.list('salesLeads').single['receivedMinor'], 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('employee portal saves a profile and monthly target', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = SalesMemory();
    w.put('clients/DIA-1001', {'id': 'DIA-1001', 'name': 'Assigned Client'});
    addTearDown(w.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: w,
            builder: (_, _) => EmployeePortal(w),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Employee profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Employee name *'),
      'Sales Person',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Reporting manager (optional)'),
      'Owner',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(w.get('employees/sales-1')['name'], 'Sales Person');
    await tester.ensureVisible(find.text('Assign clients'));
    await tester.tap(find.text('Assign clients'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assigned Client'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save assignments'));
    await tester.pumpAndSettle();
    expect(w.get('employees/sales-1')['clientIds'], ['DIA-1001']);

    await tester.ensureVisible(find.text('Set monthly target').last);
    await tester.tap(find.text('Set monthly target').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sales to close *'),
      '5',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Won deal value target (INR) *'),
      '5000.00',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(w.get('salesTargets/sales-1_${businessMonth()}')['wins'], 5);
    expect(
      w.get('salesTargets/sales-1_${businessMonth()}')['amountMinor'],
      500000,
    );
    expect(tester.takeException(), isNull);
  });
  test('owner tracking uses existing workflow events with the correct employee and month', () {
    final at = DateTime(2026, 11, 10).millisecondsSinceEpoch;
    final stats = ClinicalActivityStats(
      [
        {
          'actorId': 'sales-1',
          'at': at,
          'entity': 'Client',
          'action': 'Created',
        },
        {
          'actorId': 'sales-1',
          'at': at,
          'entity': 'Questionnaire',
          'action': 'Saved',
        },
        {
          'actorId': 'sales-1',
          'at': at,
          'entity': 'Report',
          'action': 'Published',
        },
        {
          'actorId': 'sales-1',
          'at': at,
          'entity': 'Check-in',
          'action': 'Updated',
        },
        {
          'actorId': 'owner-1',
          'at': at,
          'entity': 'Client',
          'action': 'Created',
        },
      ],
      'sales-1',
      '2026-11',
    );
    expect(stats.total, 4);
    expect(stats.clientCreates, 1);
    expect(stats.questionnaires, 1);
    expect(stats.publishedPlans, 1);
    expect(stats.checkins, 1);
  });
}
