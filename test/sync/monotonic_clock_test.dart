import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/sync/monotonic_clock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(PlatformMonotonicClock.channelName);
  const clock = PlatformMonotonicClock();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void answer(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  test('reads elapsedRealtime and the boot count from the channel', () async {
    final calls = <String>[];
    answer((call) async {
      calls.add(call.method);
      return {'elapsedRealtimeMs': 123456789, 'bootCount': 42};
    });

    final reading = await clock.read();

    expect(calls, ['read']);
    expect(reading!.elapsedRealtimeMs, 123456789);
    expect(reading.bootCount, 42);
  });

  test('a device without a boot count reads it as null', () async {
    answer((call) async => {'elapsedRealtimeMs': 5, 'bootCount': null});

    final reading = await clock.read();

    expect(reading!.elapsedRealtimeMs, 5);
    expect(reading.bootCount, isNull);
  });

  test('no handler on this engine (the headless background drain) is no '
      'reading, not an error', () async {
    expect(await clock.read(), isNull);
  });

  test('a platform failure is no reading', () async {
    answer((call) async => throw PlatformException(code: 'boom'));

    expect(await clock.read(), isNull);
  });

  test('a reply without elapsedRealtimeMs is no reading', () async {
    answer((call) async => {'bootCount': 1});

    expect(await clock.read(), isNull);
  });
}
