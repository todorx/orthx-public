import 'package:flutter/material.dart';

import '../data/saint_icons.dart';
import '../models/saint.dart';
import '../services/read_aloud.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/reading_page.dart';
import '../theme/read_aloud_controls.dart';
import '../theme/readable_width.dart';
import '../theme/saint_tile.dart';
import '../viewmodels/pravoslaven_viewmodel.dart';
import 'calendar/row_card.dart';
import 'calendar/saint_dialog.dart' show SaintDetails, saintSubtitle;

// The feast lines moved with the model; tests and callers still find them
// here.
export '../models/saint.dart' show feastLabel, feastOf;

/// Whether [query] begins a word of [text], not just occurs inside one:
/// "илија" begins a word of "свети илија" but is only inside "василија".
bool startsAWord(String text, String query) {
  if (query.isEmpty) return false;
  final letter = RegExp(r'[\p{L}\p{N}]', unicode: true);
  var i = text.indexOf(query);
  while (i >= 0) {
    if (i == 0 || !letter.hasMatch(text[i - 1])) return true;
    i = text.indexOf(query, i + 1);
  }
  return false;
}

class SaintsScreen extends StatefulWidget {
  const SaintsScreen({
    super.key,
    required this.viewModel,
    this.requestedSaintId,
    this.onRequestedSaintHandled,
  });

  final PravoslavenViewModel viewModel;

  /// The id of a saint the calendar asked to open.
  final String? requestedSaintId;
  final VoidCallback? onRequestedSaintHandled;

  @override
  State<SaintsScreen> createState() => _SaintsScreenState();
}

class _SaintsScreenState extends State<SaintsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Saint? _selectedSaint;

  /// The request already acted on, so the same tap is not reopened on every
  /// rebuild. Held as the id rather than a flag: a flag meant that once one
  /// saint had been opened from the calendar, tapping a second did nothing.
  String? _handledRequest;

  /// Whether the page was opened to show one saint (a saint tapped on the
  /// day): then backing out of the saint leaves the page, back to the day.
  bool get _openedForSaint => widget.requestedSaintId != null;

  @override
  void initState() {
    super.initState();
    if (widget.requestedSaintId != null) _openRequestedSaint();
  }

  @override
  void didUpdateWidget(covariant SaintsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requested = widget.requestedSaintId;
    if (requested != null && requested != _handledRequest) {
      _openRequestedSaint();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Opens the saint the calendar asked for, by its id.
  Future<void> _openRequestedSaint() async {
    final requested = widget.requestedSaintId;
    if (requested == null) return;
    _handledRequest = requested;
    await widget.viewModel.loadSaintCatalogue();
    if (!mounted) return;
    final saint = widget.viewModel.saintById(requested);
    widget.onRequestedSaintHandled?.call();
    if (saint != null) setState(() => _selectedSaint = saint);
  }

  /// A saint tapped in the list opens as a page of its own over the list, so
  /// that the thumbnail can fly to the icon at its head.
  void _openSaintPage(Saint saint) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            // The page keeps clear of the status bar itself: its icon runs
            // up under it.
            (context) => Scaffold(
              body: ReadableWidth(
                child: _SaintPage(
                  saint: saint,
                  heroTag: _iconTag(saint),
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedSaint;
    if (selected != null) {
      return PopScope(
        // Back from a saint opened out of the list returns to the list; one
        // opened from the day leaves the page, back to the day.
        canPop: _openedForSaint,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _selectedSaint = null);
        },
        child: _SaintPage(
          saint: selected,
          onBack: () {
            if (_openedForSaint) {
              Navigator.of(context).maybePop();
            } else {
              setState(() => _selectedSaint = null);
            }
          },
        ),
      );
    }

    // The list keeps clear of the status bar; a saint's page does that
    // itself, under its icon.
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final catalog = widget.viewModel.saintCatalogue;
          final query = _searchQuery.trim().toLowerCase();
          // Typed in Latin letters, the query also looks for the Cyrillic it
          // spells: "kliment" finds Климент, not only an English name.
          final cyrillic = latinToCyrillic(query);
          final matching =
              query.isEmpty
                  ? catalog
                  : catalog
                      .where(
                        (e) =>
                            e.searchKey.contains(query) ||
                            e.searchKey.contains(cyrillic),
                      )
                      .toList();
          // A name that starts with the query comes before one that only has
          // its letters inside: "Илија" before "Василија". Each group keeps
          // the catalogue's order.
          final filteredSaints =
              query.isEmpty
                  ? matching
                  : [
                    for (final e in matching)
                      if (startsAWord(e.searchKey, query) ||
                          startsAWord(e.searchKey, cyrillic))
                        e,
                    for (final e in matching)
                      if (!startsAWord(e.searchKey, query) &&
                          !startsAWord(e.searchKey, cyrillic))
                        e,
                  ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageTopBar(
                title: 'Светители',
                backLabel: 'Назад',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kPageMargin,
                  AppSpace.xs,
                  kPageMargin,
                  AppSpace.m,
                ),
                child: AppSearchField(
                  hint: 'Пребарајте светители...',
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  onClear: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                ),
              ),
              Expanded(
                child:
                    filteredSaints.isEmpty
                        ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kPageMargin,
                            ),
                            child: Text(
                              'Нема пронајдено светители.',
                              textAlign: TextAlign.center,
                              style: uiTextStyle(
                                AppType.body,
                                color: context.colors.muted,
                              ),
                            ),
                          ),
                        )
                        : ListView.separated(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(
                            kPageMargin,
                            AppSpace.xs,
                            kPageMargin,
                            AppSpace.xxl,
                          ),
                          itemCount: filteredSaints.length,
                          separatorBuilder:
                              (_, _) => const SizedBox(height: AppSpace.s),
                          itemBuilder: (context, index) {
                            final entry = filteredSaints[index];
                            return _SaintRow(
                              entry: entry,
                              onTap: () => _openSaintPage(entry),
                            );
                          },
                        ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A Latin-letter spelling of Macedonian ("sveti kliment", "gjorgji",
/// "Đorđi") in Cyrillic. Text with no Latin letters comes back unchanged.
String latinToCyrillic(String text) {
  const pairs = {
    'dzh': 'џ',
    'dž': 'џ',
    'gj': 'ѓ',
    'kj': 'ќ',
    'lj': 'љ',
    'nj': 'њ',
    'zh': 'ж',
    'ch': 'ч',
    'sh': 'ш',
    'dz': 'ѕ',
  };
  const single = {
    'a': 'а',
    'b': 'б',
    'v': 'в',
    'g': 'г',
    'd': 'д',
    'e': 'е',
    'z': 'з',
    'i': 'и',
    'j': 'ј',
    'k': 'к',
    'l': 'л',
    'm': 'м',
    'n': 'н',
    'o': 'о',
    'p': 'п',
    'r': 'р',
    's': 'с',
    't': 'т',
    'u': 'у',
    'f': 'ф',
    'h': 'х',
    'c': 'ц',
    'y': 'ј',
    'w': 'в',
    'q': 'к',
    'x': 'кс',
    'č': 'ч',
    'ć': 'ќ',
    'š': 'ш',
    'ž': 'ж',
    'đ': 'ѓ',
    'ǵ': 'ѓ',
    'ḱ': 'ќ',
  };
  final lower = text.toLowerCase();
  final out = StringBuffer();
  for (var i = 0; i < lower.length;) {
    final three = i + 3 <= lower.length ? lower.substring(i, i + 3) : '';
    final two = i + 2 <= lower.length ? lower.substring(i, i + 2) : '';
    if (pairs.containsKey(three)) {
      out.write(pairs[three]);
      i += 3;
    } else if (pairs.containsKey(two)) {
      out.write(pairs[two]);
      i += 2;
    } else {
      out.write(single[lower[i]] ?? lower[i]);
      i += 1;
    }
  }
  return out.toString();
}

/// The tag a saint's thumbnail flies by to the icon on the saint's page.
String _iconTag(Saint saint) => 'saint-icon:${saint.id}';

/// A catalogue card of its own: the saint's tile, the name, the feast, and a
/// chevron. A screen reader reads it as one button.
class _SaintRow extends StatelessWidget {
  const _SaintRow({required this.entry, required this.onTap});

  final Saint entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final feast = feastOf(entry, prefix: false);
    return RowCard(
      onTap: onTap,
      leading: SaintTile(name: entry.name, heroTag: _iconTag(entry)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.name,
            style: uiTextStyle(
              AppType.body,
              weight: 600,
              color: c.ink,
              height: 1.3,
            ),
          ),
          if (feast != null) ...[
            const SizedBox(height: 2),
            Text(
              feast,
              style: uiTextStyle(AppType.small, color: c.muted, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}

/// What a saint's page is read aloud as: the name, then the life and the
/// spiritual lesson a sentence at a time. Saints without a life of their own
/// are not read: the blessing that stands in for one is the same for all.
List<String> spokenSaint(Saint saint) {
  final life = SaintReading.of(saint).life;
  final lesson = saint.lesson?.trim();
  return [
    spokenHeading(saint.name),
    if (life != null) ...splitForSpeech(life),
    if (lesson != null && lesson.isNotEmpty) ...[
      'Духовна поука.',
      ...splitForSpeech(lesson),
    ],
  ];
}

/// One saint on a page of its own: the back bar with the listen button, then
/// the same content the day's sheet shows, and the reading bar over the
/// bottom while it is read aloud.
class _SaintPage extends StatefulWidget {
  const _SaintPage({required this.saint, required this.onBack, this.heroTag});

  final Saint saint;

  /// The tag of the list's thumbnail, which flies to the page's icon.
  final Object? heroTag;
  final VoidCallback onBack;

  @override
  State<_SaintPage> createState() => _SaintPageState();
}

class _SaintPageState extends State<_SaintPage> {
  /// What this page reads aloud as.
  late final String _readingOwner = 'saint:${widget.saint.id}';

  @override
  void dispose() {
    ReadAloud.instance.stopFor(_readingOwner);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saint = widget.saint;
    final readable = SaintReading.of(saint).life != null;
    return ReadingPage(
      icon: SaintIcons.assetFor(saint.name),
      title: saint.name,
      below: saintSubtitle(context, saint),
      iconHeroTag: widget.heroTag,
      onBack: widget.onBack,
      backLabel: 'Назад кон светителите',
      trailing:
          readable
              ? ListenButton(
                owner: _readingOwner,
                label: 'Слушај го житието на глас',
                onListen:
                    () => ReadAloud.instance.speak(
                      _readingOwner,
                      spokenSaint(saint),
                    ),
              )
              : null,
      overlay: ReadAloudBar(owner: _readingOwner, bottomSafeArea: true),
      children: [SaintDetails(saint: saint, showHead: false, cards: false)],
    );
  }
}
