import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

typedef Record = Map<String, dynamic>;

Record record(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
String label(Object? value) => value?.toString() ?? '';
String newId(String prefix) =>
    '$prefix-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';

class Workspace extends ChangeNotifier {
  Workspace(
    FirebaseFirestore db,
    this.uid, {
    String? workspaceId,
    this.accountName = '',
    this.accountEmail = '',
  }) : _db = db,
       preview = false,
       workspaceId = workspaceId ?? uid,
       _previewSales = false;
  final String workspaceId;
  final String accountName, accountEmail;
  String _memberName = '';
  String get displayName =>
      !isOwner && _memberName.isNotEmpty ? _memberName : accountName;
  final bool _previewSales;
  bool get isOwner => !_previewSales && workspaceId == uid;
  String get roleLabel => isOwner ? 'Owner' : 'Diet plan generator';
  bool canOpen(String route) =>
      !const {'usage', 'generators', 'sales'}.contains(route) &&
      (isOwner ||
          const {
            'dashboard',
            'clients',
            'plans',
            'create',
            'progress',
            'credits',
            'analysis',
            'notifications',
            'settings',
            'report-editor',
          }.contains(route));
  List<String> get readableCollections => isOwner
      ? collections
            .where((name) => name != 'personalNotificationReads')
            .toList()
      : const [
          'clients',
          'assessments',
          'plans',
          'checkins',
          'generations',
          'entitlements',
          'activity',
          'usageEvents',
          'notifications',
          'personalNotificationReads',
        ];
  bool canWrite(String path) =>
      isOwner ||
      const {
        'clients',
        'assessments',
        'plans',
        'checkins',
        'activity',
        'personalNotificationReads',
      }.contains(path.split('/').first);
  Workspace.preview({bool salesAssociate = false})
    : _db = null,
      uid = salesAssociate ? 'demo-associate-1' : 'demo-owner',
      accountName = salesAssociate ? 'Sample generator' : 'Sample owner',
      accountEmail = salesAssociate
          ? 'generator@example.invalid'
          : 'owner@example.invalid',
      workspaceId = 'demo-owner',
      preview = true,
      _previewSales = salesAssociate {
    loaded = true;
  }
  final FirebaseFirestore? _db;
  final bool preview;
  FirebaseFirestore get db =>
      _db ?? (throw StateError('Sign in to save changes to your workspace.'));
  final String uid;
  final _records = <String, Record>{};
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final _snapshots = <String, QuerySnapshot<Record>>{};
  DocumentSnapshot<Record>? _rootSnapshot;
  bool _closed = false;
  Timer? _startupTimer;

  static const collections = [
    'settings',
    'clients',
    'assessments',
    'plans',
    'checkins',
    'trash',
    'activity',
    'notificationReads',
    'personalNotificationReads',
    'generations',
    'invoices',
    'creditLedger',
    'notifications',
    'entitlements',
    'files',
    'members',
    'employees',
    'salesLeads',
    'salesTasks',
    'salesTargets',
    'salesPayments',
    'usageEvents',
  ];
  static const serverOwned = [
    'generations',
    'invoices',
    'creditLedger',
    'notifications',
    'entitlements',
    'files',
    'usageEvents',
  ];

  bool loaded = false;
  bool live = false;
  Object? error;
  final optionalFailures = <String>{};
  static const optionalCollections = {
    'usageEvents',
    'members',
    'employees',
    'salesLeads',
    'salesTasks',
    'salesTargets',
    'salesPayments',
  };
  DocumentReference<Record> get root =>
      db.collection('workspaces').doc(workspaceId);
  DocumentReference<Record> _ref(String path) =>
      root.collection(path.split('/').first).doc(path.split('/').last);
  int revision(String path) =>
      (_records[path]?['revision'] as num?)?.toInt() ?? 0;

  Record get(String path) {
    final entry = _records[path];
    if (entry == null) return {};
    if (path.startsWith('members/')) {
      return {...record(entry), 'id': path.split('/').last};
    }
    if (entry['active'] == false) return {};
    if (path.startsWith('entitlements/')) return record(entry);
    return {
      ...record(entry['payload']),
      'id': path.split('/').last,
      if (path.startsWith('activity/') &&
          record(entry['payload'])['actorId'] == null)
        'actorId': entry['createdBy'],
    };
  }

  List<Record> list(String collection) => _records.keys
      .where((path) => path.startsWith('$collection/'))
      .map(get)
      .where((item) => item.isNotEmpty)
      .toList();

  // Sample-only memory writes never pass through a Firebase client.
  void applyPreview(Map<String, Record> changes) {
    if (!preview) {
      throw StateError('Sample data cannot modify a live workspace.');
    }
    for (final entry in changes.entries) {
      final value = record(jsonDecode(jsonEncode(entry.value)));
      _records[entry.key] =
          entry.key.startsWith('members/') ||
              entry.key.startsWith('entitlements/')
          ? value
          : {
              'payload': value,
              'active': true,
              'revision': revision(entry.key) + 1,
            };
    }
    notifyListeners();
  }

  Workspace previewAs(bool salesAssociate) {
    if (!preview) {
      throw StateError('Use real sign-in to switch a live account.');
    }
    final next = Workspace.preview(salesAssociate: salesAssociate);
    for (final e in _records.entries) {
      next._records[e.key] = record(jsonDecode(jsonEncode(e.value)));
    }
    return next;
  }

  void _checkUser() {
    if (preview) throw StateError('Sign in to save changes to your workspace.');
    if (_closed || FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('The workspace session has ended.');
    }
  }

  Future<void> connect() async {
    _startupTimer = Timer(const Duration(seconds: 20), () {
      if (!loaded) _fail(TimeoutException('Workspace connection timed out.'));
    });
    try {
      if (!isOwner) {
        final member = root.collection('members').doc(uid);
        _validateMembership((await member.get()).data());
        _subscriptions.add(
          member.snapshots().listen((snapshot) {
            try {
              _validateMembership(snapshot.data());
            } catch (e) {
              _fail(e);
            }
          }, onError: _fail),
        );
      } else {
        await db.runTransaction((tx) async {
          _checkUser();
          final existing = await tx.get(root);
          if (!existing.exists) {
            tx.set(root, {
              'ownerId': uid,
              'schemaVersion': 1,
              'createdAt': FieldValue.serverTimestamp(),
            });
          } else if (existing.data()?['ownerId'] != uid) {
            throw StateError('Workspace unavailable.');
          }
        });
      }
      _checkUser();
      if (error != null) return;
      _subscriptions.add(
        root.snapshots(includeMetadataChanges: true).listen((snapshot) {
          _rootSnapshot = snapshot;
          _publish();
        }, onError: _fail),
      );
      for (final name in readableCollections) {
        _subscriptions.add(
          collectionQuery(name)
              .snapshots(includeMetadataChanges: true)
              .listen(
                (snapshot) {
                  optionalFailures.remove(name);
                  _snapshots[name] = snapshot;
                  _publish();
                },
                onError: (Object e) {
                  if (optionalCollections.contains(name)) {
                    optionalFailures.add(name);
                    _snapshots.remove(name);
                    _records.removeWhere(
                      (path, _) => path.startsWith('$name/'),
                    );
                    _publish();
                  } else {
                    _fail(e);
                  }
                },
              ),
        );
      }
      _subscriptions.add(
        db.snapshotsInSync().listen((_) => _publish(), onError: _fail),
      );
    } catch (exception) {
      _fail(exception);
    }
  }

  Query<Record> collectionQuery(String name) {
    final query = root.collection(name);
    if (name == 'personalNotificationReads') {
      return query.where('payload.actorId', isEqualTo: uid);
    }
    if (isOwner) return query;
    if (name == 'usageEvents') {
      return query.where('payload.actorId', isEqualTo: uid);
    }
    if (name == 'activity') return query.where('createdBy', isEqualTo: uid);
    if (name == 'employees') return query.where('id', isEqualTo: uid);
    if (const ['salesLeads', 'salesTasks', 'salesTargets'].contains(name)) {
      return query.where('payload.assignedTo', isEqualTo: uid);
    }
    return query;
  }

  Future<void> refreshUsage() async {
    if (preview) {
      notifyListeners();
      return;
    }
    _checkUser();
    if (error != null) {
      throw StateError('This workspace session is unavailable.');
    }
    final snapshot = await collectionQuery('usageEvents')
        .get()
        .timeout(const Duration(seconds: 20));
    _checkUser();
    if (error != null) {
      throw StateError('This workspace session is unavailable.');
    }
    _records.removeWhere((path, _) => path.startsWith('usageEvents/'));
    for (final doc in snapshot.docs) {
      _records['usageEvents/${doc.id}'] = doc.data();
    }
    optionalFailures.remove('usageEvents');
    notifyListeners();
  }

  void _validateMembership(Record? data) {
    if (!['dietPlanGenerator', 'salesAssociate'].contains(data?['role']) ||
        data?['active'] != true) {
      throw StateError('Your access to this workspace has ended.');
    }
    _memberName = label(data?['name']);
    if (loaded) notifyListeners();
  }

  void _publish() {
    final owner = _rootSnapshot;
    if (_closed ||
        error != null ||
        owner == null ||
        _snapshots.length + optionalFailures.length !=
            readableCollections.length) {
      return;
    }
    final metadata = [
      owner.metadata,
      ..._snapshots.values.map((snapshot) => snapshot.metadata),
    ];
    live = metadata.every((item) => !item.isFromCache);
    if (!live || metadata.any((item) => item.hasPendingWrites)) {
      notifyListeners();
      return;
    }
    if (owner.data()?['ownerId'] != workspaceId) {
      _records.clear();
      _fail(StateError('Workspace unavailable.'));
      return;
    }
    for (final MapEntry(key: name, value: snapshot) in _snapshots.entries) {
      final paths = snapshot.docs.map((doc) => '$name/${doc.id}').toSet();
      _records.removeWhere(
        (path, _) => path.startsWith('$name/') && !paths.contains(path),
      );
      for (final doc in snapshot.docs) {
        final path = '$name/${doc.id}';
        final data = doc.data();
        if (serverOwned.contains(name) ||
            ((data['revision'] as num?) ?? 0) >= revision(path)) {
          _records[path] = data;
        }
      }
    }
    loaded = true;
    _startupTimer?.cancel();
    notifyListeners();
  }

  void _fail(Object exception) {
    if (_closed || error != null) return;
    _startupTimer?.cancel();
    error = exception;
    live = false;
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _subscriptions.clear();
    _records.clear();
    notifyListeners();
  }

  Map<String, int> revisions() => {
    for (final path in _records.keys) path: revision(path),
  };

  Future<void> save(
    Map<String, Record?> changes,
    Map<String, int> expected,
  ) async {
    if (changes.values.any((value) => value?['workflowTest'] == true)) {
      throw StateError(
        'Workflow test output cannot be saved to your practice.',
      );
    }

    if (preview &&
        changes.isNotEmpty &&
        changes.keys.every(
          (p) =>
              p.startsWith('personalNotificationReads/') ||
              p.startsWith('notificationReads/'),
        ) &&
        changes.values.every((v) => v != null)) {
      applyPreview(changes.map((k, v) => MapEntry(k, v!)));
      return;
    }
    if (preview &&
        isOwner &&
        changes.keys.every(
          (p) => const {
            'salesLeads',
            'salesTasks',
            'salesPayments',
            'employees',
            'salesTargets',
            'activity',
          }.contains(p.split('/').first),
        ) &&
        changes.values.every((v) => v != null)) {
      applyPreview(changes.map((k, v) => MapEntry(k, v!)));
      return;
    }
    _checkUser();
    if (!loaded || error != null) throw StateError('Workspace unavailable.');
    if (changes.isEmpty || changes.length > 150) {
      throw StateError('Invalid number of changes.');
    }
    for (final change in changes.entries) {
      if (!canWrite(change.key) || (!isOwner && changes[change.key] == null)) {
        throw StateError('Your role cannot change this record.');
      }
      if (serverOwned.contains(change.key.split('/').first)) {
        throw StateError('This record is read-only.');
      }
      if (utf8.encode(jsonEncode(change.value)).length > 700000) {
        throw StateError('Record is too large.');
      }
    }
    await db.runTransaction((tx) async {
      _checkUser();
      final paths = changes.keys.toList();
      final previous = await Future.wait(
        paths.map((path) => tx.get(_ref(path))),
      );
      _checkUser();
      for (var index = 0; index < paths.length; index++) {
        final path = paths[index];
        final entry = previous[index].data();
        final oldRevision = (entry?['revision'] as num?)?.toInt() ?? 0;
        if (oldRevision != (expected[path] ?? 0)) {
          throw StateError(
            'This record changed on another device. Reopen it and try again.',
          );
        }
        final active = changes[path] != null;
        if (!active && entry == null) continue;
        tx.set(_ref(path), {
          'workspaceId': workspaceId,
          'id': path.split('/').last,
          'schemaVersion': 1,
          'createdBy': entry?['createdBy'] ?? uid,
          'createdAt': entry?['createdAt'] ?? FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
          'revision': oldRevision + 1,
          'active': active,
          'payload': changes[path] ?? entry?['payload'],
        });
      }
    });
  }

  Future<void> action(
    Map<String, Record?> changes,
    Map<String, int> expected, {
    required String action,
    required String entity,
    required String title,
    Record details = const {},
  }) {
    final id = newId('EVENT');
    return save({
      ...changes,
      'activity/$id': {
        'id': id,
        'action': action,
        'entity': entity,
        'label': title,
        'details': details,
        'actorId': uid,
        'at': DateTime.now().millisecondsSinceEpoch,
      },
    }, expected);
  }

  @override
  void dispose() {
    _closed = true;
    _records.clear();
    _startupTimer?.cancel();
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }
}
