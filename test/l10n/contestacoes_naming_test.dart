import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no_user_facing_string_says_recurso_or_recorrer', () {
    final lines = File('lib/l10n/strings.dart').readAsLinesSync();
    final offending = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trimLeft();
      if (line.startsWith('//')) continue;
      if (RegExp('recurs|recorr', caseSensitive: false).hasMatch(line)) {
        offending.add('strings.dart:${i + 1}: $line');
      }
    }
    expect(
      offending,
      isEmpty,
      reason: 'The app copy says "contestação", never "recurso/recorrer".',
    );
  });
}
