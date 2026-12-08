/// An account is real once Authentication acknowledges it. If membership fails,
/// retain that account and report its UID rather than create it a second time.
class GeneratorAccessIncomplete extends StateError {
  GeneratorAccessIncomplete(this.uid)
    : super(
        'The Firebase login was created, but practice access was not confirmed. '
        'Use Grant existing account access with account ID $uid. '
        'Do not create this login again.',
      );
  final String uid;
}

Future<String> createAndGrantGenerator({
  required Future<String> Function() createAccount,
  required Future<void> Function(String uid) grantAccess,
  required Future<void> Function() closeSession,
}) async {
  try {
    final uid = await createAccount();
    if (uid.isEmpty) throw StateError('Firebase did not return an account ID.');
    try {
      await grantAccess(uid);
    } catch (_) {
      throw GeneratorAccessIncomplete(uid);
    }
    return uid;
  } finally {
    // Cleanup must never report a confirmed grant as failed, inviting retries.
    try {
      await closeSession();
    } catch (_) {
      // This isolated session does not own or replace the owner's session.
    }
  }
}

String generatorLoginError(String code) => switch (code) {
  'email-already-in-use' => 'This email already has a Firebase login. Use Grant existing account access with its Firebase account ID.',
  'operation-not-allowed' => 'Enable Email/Password sign-in in Firebase Authentication before creating a login.',
  'weak-password' => 'Choose a stronger temporary password that meets your Firebase password policy.',
  'invalid-email' => 'Enter a valid login email address.',
  'network-request-failed' =>
    'Firebase could not be reached. Check your connection before trying again.',
  'too-many-requests' || 'quota-exceeded' => 'Firebase has temporarily limited account creation. Wait before trying again.',
  _ =>
    'Firebase could not create this login ($code). No practice access was granted.',
};
