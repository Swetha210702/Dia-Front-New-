import 'package:dietograms/generator_login.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'only grants the newly acknowledged UID and closes its isolated session',
    () async {
      final events = <String>[];
      final uid = await createAndGrantGenerator(
        createAccount: () async {
          events.add('create');
          return 'new-generator';
        },
        grantAccess: (uid) async {
          events.add('grant:$uid');
        },
        closeSession: () async {
          events.add('close');
        },
      );
      expect(uid, 'new-generator');
      expect(events, ['create', 'grant:new-generator', 'close']);
    },
  );
  test('failed Authentication creation never grants access and still closes the session', () async {
    var granted = false, closed = false;
    await expectLater(
      createAndGrantGenerator(
        createAccount: () async => throw StateError('Email already exists'),
        grantAccess: (_) async {
          granted = true;
        },
        closeSession: () async {
          closed = true;
        },
      ),
      throwsStateError,
    );
    expect(granted, isFalse);
    expect(closed, isTrue);
  });
  test('an unconfirmed membership retains the real account UID for recovery without another signup', () async {
    var creates = 0, closed = false;
    await expectLater(
      createAndGrantGenerator(
        createAccount: () async {
          creates++;
          return 'recoverable-uid';
        },
        grantAccess: (_) async => throw StateError('Permission denied'),
        closeSession: () async {
          closed = true;
        },
      ),
      throwsA(
        isA<GeneratorAccessIncomplete>()
            .having((e) => e.uid, 'recovery UID', 'recoverable-uid')
            .having(
              (e) => e.message,
              'recovery instructions',
              contains('Do not create this login again'),
            ),
      ),
    );
    expect(creates, 1);
    expect(closed, isTrue);
  });
  test(
    'session cleanup cannot turn a successful grant into a failure',
    () async {
      expect(
        await createAndGrantGenerator(
          createAccount: () async => 'saved-uid',
          grantAccess: (_) async {},
          closeSession: () async => throw StateError('Cleanup failed'),
        ),
        'saved-uid',
      );
    },
  );
  test('an empty account response never grants a membership', () async {
    var granted = false;
    await expectLater(
      createAndGrantGenerator(
        createAccount: () async => '',
        grantAccess: (_) async {
          granted = true;
        },
        closeSession: () async {},
      ),
      throwsStateError,
    );
    expect(granted, isFalse);
  });
  test(
    'existing accounts are connected without resetting their credentials',
    () {
      expect(
        generatorLoginError('email-already-in-use'),
        contains('Grant existing account access'),
      );
      expect(
        generatorLoginError('operation-not-allowed'),
        contains('Email/Password'),
      );
    },
  );
}
