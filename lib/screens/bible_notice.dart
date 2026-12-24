import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Required by the Macedonian Bible Association wherever its text is shown.
const String kBibleCopyrightNotice =
    '© Македонско библиско здружение. Сите права задржани. '
    'Копирање, фотографирање, снимање и умножување на текстот '
    'без писмена дозвола на сопственикот на авторските права е забрането.';

/// The copyright line pinned under the Bible text: on the Bible tab, in the
/// search and in the calendar's reading dialog. Pinned rather than placed
/// after the last verse so that it is on screen whenever the text is.
class BibleCopyrightNotice extends StatelessWidget {
  const BibleCopyrightNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(kPageMargin, 8, kPageMargin, 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      child: Text(
        kBibleCopyrightNotice,
        textAlign: TextAlign.center,
        // Pinned under the text, so it grows only so far: at the largest
        // sizes the notice would otherwise take the room of the Scripture.
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
        style: uiTextStyle(11, height: 1.4, color: c.muted),
      ),
    );
  }
}
