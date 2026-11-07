import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/ui/app_theme.dart';

import 'app_theme_test.dart' show contrastRatio;

void main() {
  test('disabled_filled_button_is_opaque', () {
    final style = buildAppTheme().filledButtonTheme.style!;
    const disabled = <WidgetState>{WidgetState.disabled};
    final background = style.backgroundColor!.resolve(disabled)!;
    final foreground = style.foregroundColor!.resolve(disabled)!;

    // The map shows through any translucent fill behind the start button.
    expect(background.a, 1.0);
    expect(foreground.a, 1.0);
    expect(contrastRatio(background, foreground), greaterThanOrEqualTo(4.5));
  });
}
