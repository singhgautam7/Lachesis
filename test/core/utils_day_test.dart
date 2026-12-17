import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/utils/day.dart';
import 'package:lachesis/features/help/guides.dart';

void main() {
  test('a weekend counts once, and only when it starts after today', () {
    expect(weekendsBetween(20261128, 20261210), 1); // Sat to Thu, as in the design
    expect(weekendsBetween(20261204, 20261205), 0); // Fri to Sat
    expect(weekendsBetween(20261204, 20261207), 1); // Fri to Mon
    expect(weekendsBetween(20261206, 20261212), 0); // Sun to next Sat
    expect(weekendsBetween(20261216, 20261216), 0);
    expect(weekendsBetween(20261216, 20261201), 0);
    expect(weekendsBetween(20261201, 20261231), 4);
  });

  test('every tracker type has a guide, without long dashes', () {
    expect(kindGuides.keys.toSet(), TrackerKind.values.toSet());
    for (final g in [...kindGuides.values, trackersGuide, newTrackerGuide, calendarGuide, insightsGuide, remindersGuide, widgetsGuide, backupGuide, entriesGuide, compareGuide, archivedGuide, shareGuide, comingUpGuide, sampleGuide, photoStorageGuide, searchGuide]) {
      final text = [g.title, g.intro, for (final s in g.steps) ...[s.$2, s.$3]].join(' ');
      expect(text.contains(RegExp('[–—]')), isFalse, reason: g.title);
    }
  });
}
