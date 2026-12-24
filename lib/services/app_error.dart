import 'package:flutter/foundation.dart';

void reportAppError(Object error, StackTrace stack, {String? context}) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'pravoslaven',
      context: context == null ? null : ErrorDescription(context),
    ),
  );
}
