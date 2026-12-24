import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/app_features.dart';

/// The labels, the icons and the screen list are parallel lists filtered by
/// the same flags. If they ever disagree the app does not crash — it puts the
/// wrong title or icon on a tab, or sends "open the Bible" to the wrong
/// screen, which is the kind of fault that ships unnoticed.
void main() {
  test('the five tabs are in the designed order', () {
    expect(kAllTabLabels, [
      'Денес',
      'Календар',
      'Библија',
      'Молитви',
      'Откриј',
    ]);
  });

  test('the filter keeps parallel lists the same length', () {
    final icons = List<IconData>.filled(kAllTabLabels.length, Icons.home);
    expect(visibleTabs(kAllTabLabels).length, visibleTabs(icons).length);
  });

  test('a hidden tab is absent and a shown tab is present', () {
    final shown = visibleTabs(kAllTabLabels);
    expect(shown.contains('Библија'), kBibleTabVisible);
    // The other four are never behind a flag, and saints are not a tab.
    expect(
      shown,
      containsAll(<String>['Денес', 'Календар', 'Молитви', 'Откриј']),
    );
    expect(shown.contains('Светители'), isFalse);
  });

  test('tab indices point at the tab they name, or are null when hidden', () {
    final shown = visibleTabs(kAllTabLabels);
    expect(todayTabIndex, shown.indexOf('Денес'));
    expect(discoverTabIndex, shown.indexOf('Откриј'));
    if (kBibleTabVisible) {
      expect(bibleTabIndex, shown.indexOf('Библија'));
    } else {
      // Null is what makes a reading open in a dialog instead of navigating.
      expect(bibleTabIndex, isNull);
    }
  });

  test('the Откриј tab is always last', () {
    expect(visibleTabs(kAllTabLabels).last, 'Откриј');
  });

  test('at least one tab is always shown', () {
    expect(visibleTabs(kAllTabLabels), isNotEmpty);
  });
}
