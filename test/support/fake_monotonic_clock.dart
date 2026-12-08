import 'package:route_monitor/sync/monotonic_clock.dart';

/// A [MonotonicClock] the test sets by hand: [reading] is what every read
/// returns (null plays a platform with no answer). [advance] moves the
/// boot-relative clock the way real time would, untouched by wall-clock
/// edits; [reboot] restarts it under a new boot count.
class FakeMonotonicClock implements MonotonicClock {
  FakeMonotonicClock({int elapsedRealtimeMs = 0, int? bootCount = 1})
    : reading = MonotonicReading(
        elapsedRealtimeMs: elapsedRealtimeMs,
        bootCount: bootCount,
      );

  MonotonicReading? reading;
  int reads = 0;

  void advance(Duration elapsed) {
    final current = reading!;
    reading = MonotonicReading(
      elapsedRealtimeMs: current.elapsedRealtimeMs + elapsed.inMilliseconds,
      bootCount: current.bootCount,
    );
  }

  void reboot() {
    reading = MonotonicReading(
      elapsedRealtimeMs: 0,
      bootCount: (reading!.bootCount ?? 0) + 1,
    );
  }

  @override
  Future<MonotonicReading?> read() async {
    reads++;
    return reading;
  }
}
