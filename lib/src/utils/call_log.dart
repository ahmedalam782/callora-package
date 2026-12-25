import 'package:flutter/foundation.dart';

/// One console line with the `[calling]` prefix. Filter the console on it to
/// follow a call from the first message to the end.
void callLog(String message) => debugPrint('[calling] $message');
