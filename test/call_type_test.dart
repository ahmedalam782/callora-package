import 'package:callora/callora.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each call type has its own wire name and comes back from it', () {
    expect(
        CallType.values.map((t) => t.wire), ['voice', 'video', 'voice_video']);
    for (final type in CallType.values) {
      expect(CallType.fromWire(type.wire), type);
    }
    expect(CallType.fromWire(null), CallType.audio);
  });
}
