import 'package:flutter/widgets.dart';

/// The app's own icons, from the font `tool/build_icon_font.py` draws out of
/// `tool/icons/`. They are used like [Icons]: `Icon(AppIcons.today)`.
abstract final class AppIcons {
  static const String _family = 'KandiloIcons';

  /// The Денес tab.
  static const IconData today = IconData(
    0xe000,
    fontFamily: _family,
  );

  /// The Календар tab.
  static const IconData calendar = IconData(
    0xe001,
    fontFamily: _family,
  );

  /// The Библија tab, and Scripture elsewhere.
  static const IconData bible = IconData(
    0xe002,
    fontFamily: _family,
  );

  /// The Молитви tab: a prayer rope.
  static const IconData prayers = IconData(
    0xe003,
    fontFamily: _family,
  );

  /// The Откриј tab.
  static const IconData discover = IconData(
    0xe004,
    fontFamily: _family,
  );

  /// No fast.
  static const IconData fastNone = IconData(
    0xe005,
    fontFamily: _family,
  );

  /// Cheese-fare.
  static const IconData fastDairy = IconData(
    0xe006,
    fontFamily: _family,
  );

  /// A fast with fish.
  static const IconData fastFish = IconData(
    0xe007,
    fontFamily: _family,
  );

  /// A fast with oil.
  static const IconData fastOil = IconData(
    0xe008,
    fontFamily: _family,
  );

  /// A strict fast, on water.
  static const IconData fastStrict = IconData(
    0xe009,
    fontFamily: _family,
  );

  /// The daily notification.
  static const IconData bell = IconData(
    0xe00a,
    fontFamily: _family,
  );

  /// The app's own кандило, as on its logo.
  static const IconData kandilo = IconData(
    0xe00b,
    fontFamily: _family,
  );

  /// A saint.
  static const IconData saint = IconData(
    0xe00c,
    fontFamily: _family,
  );

  /// Holy places.
  static const IconData holyPlace = IconData(
    0xe00d,
    fontFamily: _family,
  );

  /// A monastery.
  static const IconData monastery = IconData(
    0xe00e,
    fontFamily: _family,
  );

  /// A church.
  static const IconData church = IconData(
    0xe00f,
    fontFamily: _family,
  );

  /// A troparion.
  static const IconData troparion = IconData(
    0xe010,
    fontFamily: _family,
  );

  /// A kontakion: its scroll on a rod.
  static const IconData kontakion = IconData(
    0xe011,
    fontFamily: _family,
  );

  /// A saint's life.
  static const IconData life = IconData(
    0xe012,
    fontFamily: _family,
  );
}
