/// A future started at most once and shared by every caller until it fails;
/// after a failure the next call starts it again.
///
/// The databases are opened through this: two screens asking at once used
/// to unscramble and write the 10 MB Bible file twice over each other.
class Once<T> {
  Once(this._start);

  final Future<T> Function() _start;
  Future<T>? _running;

  Future<T> call() {
    final running = _running ??= _start();
    running.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_running, running)) _running = null;
      },
    );
    return running;
  }
}
