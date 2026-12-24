/// Which of the optional parts of the app are shown.
///
/// Both are shown: permission for the Bible text and for the житија is
/// granted, and the owner turned them on on 12 November 2026. Setting a flag
/// to false hides the way in to that screen and nothing else -- the screen,
/// its data and its tests all stay, and the calendar opens a reading or a
/// saint in a dialog instead. See the note at the bottom of this file.
library;

/// Whether the Bible tab appears in the navigation.
///
/// Permission for the Macedonian Bible text is confirmed. The text is shown
/// only with capture protection and the Macedonian Bible Association's copyright
/// notice — see lib/services/screen_protection.dart and BibleCopyrightNotice.
const bool kBibleTabVisible = true;

/// Whether the saints catalogue is reachable: the Светители card on the
/// Откриј tab, and a saint tapped on the day opening the saints screen. Saints
/// are not a tab any more.
///
/// Permission from the copyright owners for the житија is granted.
const bool kSaintsTabVisible = false;

/// Whether a commemoration opens a page of its own. Off while the житија are
/// not shipped.
const bool kSaintPagesVisible = false;

/// Every tab the app can show, in order. The list never changes; a hidden tab
/// is dropped from it by [visibleTabs].
const List<String> kAllTabLabels = [
  'Денес',
  'Календар',
  'Библија',
  'Молитви',
  'Откриј',
];

// Positions in the full tab list.
const int _bibleTab = 2;

bool _tabVisible(int index) => switch (index) {
  _bibleTab => kBibleTabVisible,
  _ => true,
};

/// Keeps only the entries for tabs that are shown.
///
/// The labels, the icons and the screens are parallel lists, so they are
/// filtered through one function rather than three copies of the same
/// condition: a tab dropped from one list but not the others would put the
/// wrong title or the wrong icon on every tab after it.
List<T> visibleTabs<T>(List<T> all) => [
  for (var i = 0; i < all.length; i++)
    if (_tabVisible(i)) all[i],
];

/// Index of the Денес tab.
const int todayTabIndex = 0;

/// Index of the Bible tab once hidden tabs are removed, or null when hidden.
int? get bibleTabIndex => kBibleTabVisible ? _bibleTab : null;

/// Index of the Молитви tab once hidden tabs are removed.
int get prayersTabIndex => visibleTabs(kAllTabLabels).indexOf('Молитви');

/// Index of the Откриј tab once hidden tabs are removed.
int get discoverTabIndex => visibleTabs(kAllTabLabels).length - 1;

// A flag here hides a screen, not the text behind it.
//
//  * The daily readings on the calendar still open a dialog showing the
//    passage from assets/db/mk_bible.dat (scrambled; see bible_cipher.dart).
//  * A saint tapped on the calendar still opens a dialog showing the житие
//    from assets/data/mpc_lives.json.
//  * Both of those files, and assets/data/orthocal_saints_mk.json, ship inside
//    the APK whatever these flags say, and can be extracted from it.
//
// If a licence requires that the content not be distributed at all, the assets
// have to come out of pubspec.yaml as well.
