import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the app is in the foreground: true at start, false while paused or
/// hidden, true again on resume. Lets a foreground-only GPS feed stand down
/// in the background, where the route's own reporter takes over.
///
///     final visible = ref.watch(appInForegroundProvider);
final appInForegroundProvider = NotifierProvider<AppInForeground, bool>(
  AppInForeground.new,
);

class AppInForeground extends Notifier<bool> {
  @override
  bool build() {
    final listener = AppLifecycleListener(
      onResume: () => state = true,
      onHide: () => state = false,
      onPause: () => state = false,
    );
    ref.onDispose(listener.dispose);
    return true;
  }
}
