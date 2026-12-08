import 'dart:async';

/// Bounds the first response without expiring an otherwise idle live session.
/// A late response can still recover after a timeout or transient error.
Stream<T> initialResponseTimeout<T>(
  Stream<T> source, {
  Duration timeout = const Duration(seconds: 20),
}) {
  StreamSubscription<T>? subscription;
  Timer? timer;
  late StreamController<T> controller;
  controller = StreamController<T>(
    sync: true,
    onListen: () {
      timer = Timer(
        timeout,
        () => controller.addError(
          TimeoutException('The session check did not respond.'),
        ),
      );
      subscription = source.listen(
        (value) {
          timer?.cancel();
          controller.add(value);
        },
        onError: (Object error, StackTrace stack) {
          timer?.cancel();
          controller.addError(error, stack);
        },
        onDone: () {
          timer?.cancel();
          controller.close();
        },
      );
    },
    onPause: () => subscription?.pause(),
    onResume: () => subscription?.resume(),
    onCancel: () {
      timer?.cancel();
      return subscription?.cancel();
    },
  );
  return controller.stream;
}
