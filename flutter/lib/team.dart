import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'forms.dart';
import 'fruits.dart';
import 'main.dart' show Connected;
import 'screens.dart';
import 'workspace.dart';

/// This chooses an entry point only; Connected still verifies membership.
String? preferredGeneratorWorkspace(String uid, List<Record> entries) {
  final shared = entries.where((entry) => entry['id'] != uid).toList();
  return shared.length == 1 ? label(shared.single['id']) : null;
}

/// The directory is discoverability only. Workspace access is checked against
/// the canonical membership document and Firestore rules on every request.
class WorkspaceChooser extends StatefulWidget {
  const WorkspaceChooser({
    super.key,
    required this.user,
    required this.dark,
    required this.toggle,
  });
  final User user;
  final bool dark;
  final VoidCallback toggle;
  @override
  State<WorkspaceChooser> createState() => _WorkspaceChooserState();
}

class _WorkspaceChooserState extends State<WorkspaceChooser> {
  String? selected;
  late Stream<List<Record>> access = loadAccess();
  int attempt = 0;
  bool manualChoice = false;
  StreamSubscription<List<Record>>? directorySubscription;
  @override
  void initState() {
    super.initState();
    watchDirectory();
  }

  void watchDirectory() {
    directorySubscription = access.listen((entries) {
      final target = preferredGeneratorWorkspace(widget.user.uid, entries);
      if (mounted && !manualChoice && target != null && selected != target) {
        setState(() => selected = target);
      }
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    directorySubscription?.cancel();
    super.dispose();
  }

  Stream<List<Record>> loadAccess() => FirebaseFirestore.instance
      .collection('userWorkspaceAccess')
      .doc(widget.user.uid)
      .collection('workspaces')
      .snapshots(includeMetadataChanges: true)
      .where((snapshot) => !snapshot.metadata.isFromCache)
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs) {...doc.data(), 'id': doc.id},
        ],
      )
      .asBroadcastStream(onCancel: (subscription) => subscription.cancel());
  void retryAccess() => setState(() {
    attempt++;
    directorySubscription?.cancel();
    access = loadAccess();
    watchDirectory();
  });
  @override
  Widget build(BuildContext context) {
    if (selected != null) {
      return Connected(
        key: ValueKey(selected),
        user: widget.user,
        workspaceId: selected,
        dark: widget.dark,
        toggle: widget.toggle,
        onSwitchWorkspace: () => setState(() {
          manualChoice = true;
          selected = null;
        }),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose workspace'),
        actions: [
          TextButton(
            onPressed: FirebaseAuth.instance.signOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: WorkspaceAccessPicker(
        key: ValueKey(attempt),
        uid: widget.user.uid,
        entries: access,
        onRetry: retryAccess,
        onSelect: (id) => setState(() => selected = id),
      ),
    );
  }
}

/// Access discovery never decides authorization. Connected checks the selected
/// workspace's owner or canonical membership before showing private data.
class WorkspaceAccessPicker extends StatefulWidget {
  const WorkspaceAccessPicker({
    super.key,
    required this.uid,
    required this.entries,
    required this.onSelect,
    required this.onRetry,
    this.timeout = const Duration(seconds: 15),
  });
  final String uid;
  final Stream<List<Record>> entries;
  final ValueChanged<String> onSelect;
  final VoidCallback onRetry;
  final Duration timeout;
  @override
  State<WorkspaceAccessPicker> createState() => _WorkspaceAccessPickerState();
}

class _WorkspaceAccessPickerState extends State<WorkspaceAccessPicker> {
  late Timer timer;
  bool timedOut = false;
  @override
  void initState() {
    super.initState();
    timer = Timer(widget.timeout, () {
      if (mounted) setState(() => timedOut = true);
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  String errorMessage(Object? error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' => 'Firebase denied the shared-workspace list. Publish the current Firestore rules, then retry.',
        'unauthenticated' =>
          'Your sign-in session needs refreshing. Sign out and sign in again.',
        'unavailable' || 'deadline-exceeded' =>
          'Firebase is not responding. Check your connection and retry.',
        _ =>
          'Could not load shared workspaces (Firebase: ${error.code}). Retry the connection.',
      };
    }
    return 'Shared workspaces have not responded. Check your connection and retry.';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Record>>(
    stream: widget.entries,
    builder: (context, snapshot) {
      if (snapshot.hasError || snapshot.hasData) timer.cancel();
      return Screen([
        heading(
          context,
          'Your workspaces',
          'Open your practice or choose a team workspace.',
        ),
        panel(
          ListTile(
            leading: const Icon(Icons.business_outlined),
            title: const Text('My practice'),
            subtitle: const Text('Your own private workspace'),
            trailing: const Icon(Icons.chevron_right),
            onTap: snapshot.hasData || snapshot.hasError || timedOut
                ? () => widget.onSelect(widget.uid)
                : null,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Shared workspaces',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Builder(
          builder: (context) {
            if (snapshot.hasError || (!snapshot.hasData && timedOut)) {
              return panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(errorMessage(snapshot.error)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: widget.onRetry,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Retry shared workspaces'),
                    ),
                  ],
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: FruitLoader(label: 'Checking shared workspaces…'),
              );
            }
            final entries = snapshot.data!
                .where((entry) => entry['id'] != widget.uid)
                .toList();
            if (entries.isEmpty) {
              return panel(
                const Text(
                  'No shared workspaces are assigned to this account.',
                ),
              );
            }
            return Column(
              children: [
                for (final entry in entries)
                  panel(
                    ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: Text(label(entry['name'])),
                      subtitle: const Text(
                        'Diet plan generator · Clients and diet plans',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => widget.onSelect(label(entry['id'])),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        const Text('Your account ID'),
        SelectableText(widget.uid),
        const Text(
          'Give this ID to your practice owner to request team access.',
        ),
      ]);
    },
  );
}

class TeamAccess extends StatelessWidget {
  const TeamAccess(this.workspace, {super.key});
  final Workspace workspace;

  Future<void> add(BuildContext context) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => GeneratorAccessDialog(
        ownerUid: workspace.uid,
        onSave: (uid, name) => setMember(uid, name, true),
      ),
    );
    if (saved == true && context.mounted) {
      message(
        context,
        'Generator access saved to Firebase. They can sign in now.',
      );
    }
  }

  Future<void> setMember(String uid, String name, bool active) async {
    if (!workspace.isOwner || workspace.preview) {
      throw StateError('Only a signed-in owner can manage team access.');
    }
    if (uid == workspace.uid || uid.isEmpty || uid.contains('/')) {
      throw StateError('Invalid account ID.');
    }
    final member = workspace.root.collection('members').doc(uid);
    final directory = workspace.db
        .collection('userWorkspaceAccess')
        .doc(uid)
        .collection('workspaces')
        .doc(workspace.workspaceId);
    final event = newId('EVENT');
    final profile = record(workspace.get('settings/profile')['profile']);
    final practice = label(profile['company']);
    await workspace.db.runTransaction((batch) async {
      final previous = (await batch.get(member)).data();
      final unchanged =
          previous?['role'] == 'dietPlanGenerator' &&
          previous?['active'] == active &&
          previous?['name'] == name;
      batch.set(member, {
        'role': 'dietPlanGenerator',
        'active': active,
        'name': name,
        'updatedBy': workspace.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (active) {
        batch.set(directory, {
          'name': practice.isEmpty ? 'Dietograms practice' : practice,
        });
      } else {
        batch.delete(directory);
      }
      if (!unchanged) {
        batch.set(workspace.root.collection('activity').doc(event), {
          'workspaceId': workspace.workspaceId,
          'id': event,
          'schemaVersion': 1,
          'createdBy': workspace.uid,
          'updatedBy': workspace.uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'revision': 1,
          'active': true,
          'payload': {
            'id': event,
            'action': active ? 'Granted team access' : 'Revoked team access',
            'entity': 'Team',
            'label': name,
            'actorId': workspace.uid,
            'at': DateTime.now().millisecondsSinceEpoch,
          },
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!workspace.isOwner) {
      return const Center(child: Text('Owner access required.'));
    }
    return Screen([
      heading(
        context,
        'Team access',
        'Owner-controlled access for your practice.',
      ),
      panel(
        const ListTile(
          leading: Icon(Icons.verified_user_outlined),
          title: Text('Owner'),
          subtitle: Text('Full access. Ownership cannot be changed here.'),
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: workspace.preview ? null : () => add(context),
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('Add diet plan generator'),
        ),
      ),
      const SizedBox(height: 20),
      if (workspace.preview)
        const Text('Sign in as the owner to manage your team.')
      else
        StreamBuilder<QuerySnapshot<Record>>(
          stream: workspace.root.collection('members').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Could not load team access. Check the Firebase rules.',
              );
            }
            if (!snapshot.hasData) {
              return const FruitLoader(label: 'Loading team…');
            }
            if (snapshot.data!.docs.isEmpty) {
              return const Text('No diet plan generators added yet.');
            }
            return Column(
              children: [
                for (final member in snapshot.data!.docs)
                  panel(
                    ListTile(
                      title: Text(label(member.data()['name'])),
                      subtitle: Text(
                        'Diet plan generator · ${member.data()['active'] == true ? 'Active' : 'Revoked'}',
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          final active = member.data()['active'] == true;
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              title: Text(
                                active ? 'Revoke access?' : 'Restore access?',
                              ),
                              content: Text(
                                active
                                    ? 'This associate will lose access to this practice on all devices.'
                                    : 'This associate will regain client and diet-plan access.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(dialog, true),
                                  child: const Text('Confirm'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true && context.mounted) {
                            await persist(
                              context,
                              setMember(
                                member.id,
                                label(member.data()['name']),
                                !active,
                              ),
                            );
                          }
                        },
                        child: Text(
                          member.data()['active'] == true
                              ? 'Revoke'
                              : 'Restore',
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
    ]);
  }
}

/// Keep the form open until Firebase acknowledges the complete access grant.
/// A single pending request owns the button, including slow/offline writes.
class GeneratorAccessDialog extends StatefulWidget {
  const GeneratorAccessDialog({
    super.key,
    required this.ownerUid,
    required this.onSave,
  });
  final String ownerUid;
  final Future<void> Function(String uid, String name) onSave;
  @override
  State<GeneratorAccessDialog> createState() => _GeneratorAccessDialogState();
}

class _GeneratorAccessDialogState extends State<GeneratorAccessDialog> {
  final uid = TextEditingController();
  final name = TextEditingController();
  final form = GlobalKey<FormState>();
  bool saving = false;
  String? error;
  Timer? slowTimer;
  bool slow = false;

  @override
  void dispose() {
    slowTimer?.cancel();
    uid.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
      slow = false;
    });
    slowTimer = Timer(const Duration(seconds: 15), () {
      if (mounted && saving) setState(() => slow = true);
    });
    try {
      await widget.onSave(uid.text.trim(), name.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) {
        setState(() {
          saving = false;
          error = saveErrorMessage(failure);
        });
      }
    } finally {
      slowTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: const Text('Add diet plan generator'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Use the generator’s existing Firebase account ID. Once access is saved, signing in opens your practice directly; no separate profile setup is required.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: name,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Generator name',
                  ),
                  maxLength: 120,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter a name.' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: uid,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Firebase account ID',
                  ),
                  maxLength: 128,
                  validator: (v) =>
                      v == null ||
                          v.trim().isEmpty ||
                          v.trim().contains('/') ||
                          v.trim() == widget.ownerUid
                      ? 'Enter the generator’s account ID.'
                      : null,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Generators can manage practice clients, questionnaires, diet plans and editing, progress, analysis, notifications, personal appearance and their own credits usage. Billing, subscriptions, deletion, automation and team management remain owner-only.',
                ),
                if (saving) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  Text(
                    slow
                        ? 'Waiting for Firebase confirmation. Keep this window open; you do not need to add the user again.'
                        : 'Saving access to Firebase…',
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: saving ? null : submit,
          child: Text(saving ? 'Saving…' : 'Grant access'),
        ),
      ],
    ),
  );
}
