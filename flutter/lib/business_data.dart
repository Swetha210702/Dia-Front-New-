export 'commercial_catalog.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'generator_login.dart';
import 'team.dart' show TeamAccess;

import 'workspace.dart';

class Consumption {
  Consumption(
    Iterable<Record> events, {
    String actor = '',
    String month = '',
    String model = '',
  }) {
    records = events
        .where(
          (e) =>
              (actor.isEmpty || e['actorId'] == actor) &&
              (month.isEmpty || label(e['at']).startsWith(month)) &&
              (model.isEmpty || e['model'] == model),
        )
        .toList();
    for (final e in records) {
      input += (e['inputTokens'] as num? ?? 0).toInt();
      output += (e['outputTokens'] as num? ?? 0).toInt();
      cached += (e['cachedInputTokens'] as num? ?? 0).toInt();
      credits += (e['credits'] as num? ?? 0).toInt();
    }
  }
  late final List<Record> records;
  int input = 0, output = 0, cached = 0, credits = 0;
  int get total => input + output;
}

Map<String, String> businessPeople(Workspace w) => {
  w.workspaceId:
      label(record(w.get('settings/profile')['profile'])['name']).isEmpty
      ? 'Practice owner'
      : label(record(w.get('settings/profile')['profile'])['name']),
  for (final m in w.list('members')) label(m['id']): label(m['name']),
};

Future<void> createAssociate(
  Workspace w, {
  required String name,
  required String email,
  required String password,
}) async {
  if (!w.isOwner) {
    throw StateError('Only the practice owner can create logins.');
  }
  if (name.trim().isEmpty ||
      name.length > 120 ||
      !RegExp(r'^\S+@\S+\.\S+$').hasMatch(email) ||
      password.length < 12 ||
      password.length > 128) {
    throw StateError(
      'Enter a name, valid email and a temporary password of 12–128 characters.',
    );
  }
  if (w.preview) {
    throw StateError('Real owner sign-in is required to create accounts.');
  }
  final user = FirebaseAuth.instance.currentUser;
  if (user?.uid != w.uid || w.uid != w.workspaceId) {
    throw StateError('Sign in as the practice owner.');
  }
  // Confirm ownership against Firebase before creating an Authentication user.
  final owner = await w.root.get(const GetOptions(source: Source.server));
  if (owner.data()?['ownerId'] != user!.uid) {
    throw StateError('Firebase could not verify practice ownership.');
  }
  final app = await Firebase.initializeApp(
    name: newId('generator-login'),
    options: Firebase.app().options,
  );
  final auth = FirebaseAuth.instanceFor(app: app);
  await createAndGrantGenerator(
    createAccount: () async {
      try {
        // Only the isolated app signs in as the newly created user.
        if (kIsWeb) await auth.setPersistence(Persistence.NONE);
        final credential = await auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        return credential.user?.uid ?? '';
      } on FirebaseAuthException catch (error) {
        throw StateError(generatorLoginError(error.code));
      }
    },
    grantAccess: (uid) async {
      if (FirebaseAuth.instance.currentUser?.uid != w.uid) {
        throw StateError('The owner session changed.');
      }
      await TeamAccess(w).setMember(uid, name.trim(), true);
    },
    closeSession: () async {
      try {
        await auth.signOut();
      } finally {
        await app.delete();
      }
    },
  );
}
