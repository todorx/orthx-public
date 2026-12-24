import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'app_widgets.dart';
import 'title_hero.dart';

/// A page to read, a saint's life or a troparion, laid out like the
/// onboarding: when there is an icon it fills the top of the screen edge to
/// edge, under the status bar, and fades into the page; the title stands on
/// its fading foot, and the text follows on the page itself, not in cards.
/// Without an icon the title opens the page under the back bar.
///
/// The back bar floats over the top. Put the page under no [SafeArea]: it
/// keeps clear of the status bar and the home indicator itself.
class ReadingPage extends StatefulWidget {
  const ReadingPage({
    super.key,
    required this.icon,
    required this.title,
    required this.onBack,
    required this.backLabel,
    required this.children,
    this.below,
    this.trailing,
    this.iconHeroTag,
    this.titleHeroTag,
    this.overlay,
  });

  /// The icon asset, or null.
  final String? icon;
  final String title;

  /// What stands under the title: the feast, a hand-written subtitle.
  final Widget? below;
  final VoidCallback onBack;
  final String backLabel;

  /// The button at the right of the back bar (listen).
  final Widget? trailing;

  /// The page's text, set on the page with the side margins.
  final List<Widget> children;

  /// The tag the icon flies by from a list's thumbnail.
  final Object? iconHeroTag;

  /// The tag the title flies by from a list row.
  final Object? titleHeroTag;

  /// Held over the foot of the page, such as the read-aloud bar.
  final Widget? overlay;

  /// The back bar's height: a 48-point button with 8 above and below.
  static const double barHeight = 64;

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  final ValueNotifier<double> _scrolled = ValueNotifier(0);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification note) {
    if (note.depth == 0 && note.metrics.axis == Axis.vertical) {
      _scrolled.value = note.metrics.pixels;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = MediaQuery.of(context);
    final statusBar = media.padding.top;
    final icon = widget.icon;
    final heroHeight = (media.size.height * 0.56).clamp(360.0, 620.0);

    final titleStyle = headingTextStyle(30, height: 1.2, color: c.ink);
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child:
              widget.titleHeroTag == null
                  ? Text(widget.title, style: titleStyle)
                  : TitleHero(
                    tag: widget.titleHeroTag!,
                    text: widget.title,
                    style: titleStyle,
                  ),
        ),
        if (widget.below case final below?) ...[
          const SizedBox(height: AppSpace.s),
          below,
        ],
      ],
    );

    final Widget top =
        icon == null
            ? Padding(
              padding: EdgeInsets.fromLTRB(
                kPageMargin,
                statusBar + ReadingPage.barHeight + AppSpace.s,
                kPageMargin,
                0,
              ),
              child: head,
            )
            : SizedBox(
              height: heroHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _IconImage(
                    asset: icon,
                    name: widget.title,
                    heroTag: widget.iconHeroTag,
                  ),
                  _Fade(page: c.page),
                  Positioned(
                    left: kPageMargin,
                    right: kPageMargin,
                    bottom: 0,
                    child: head,
                  ),
                ],
              ),
            );

    // Text scrolling up under the status bar is hidden by a strip of the
    // page colour, which comes in once the icon has gone by.
    final bandFrom =
        icon == null ? 0.0 : heroHeight - statusBar - ReadingPage.barHeight;

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: top),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          kPageMargin,
                          AppSpace.xl,
                          kPageMargin,
                          AppSpace.xxxl + media.padding.bottom,
                        ),
                        sliver: SliverList.list(children: widget.children),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: statusBar,
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _scrolled,
                    builder:
                        (context, scrolled, _) => ColoredBox(
                          color: c.page.withValues(
                            alpha: ((scrolled - bandFrom) / 40).clamp(0.0, 1.0),
                          ),
                        ),
                  ),
                ),
              ),
              Positioned(
                top: statusBar,
                left: 0,
                right: 0,
                child: PageTopBar(
                  onBack: widget.onBack,
                  backLabel: widget.backLabel,
                  trailing: widget.trailing,
                ),
              ),
            ],
          ),
        ),
        if (widget.overlay case final overlay?) overlay,
      ],
    );
  }
}

/// The icon across the top of the page, cropped toward the face and enlarged
/// past the painted frame of the panel, so its edges never show.
class _IconImage extends StatelessWidget {
  const _IconImage({required this.asset, required this.name, this.heroTag});

  final String asset;
  final String name;
  final Object? heroTag;

  /// How far the icon is enlarged beyond covering the space: enough to take
  /// the panel's border, about a tenth of its width each side, off the page.
  static const double zoom = 1.3;

  /// Where the icon is held while enlarged: a little above the middle, where
  /// the face is.
  static const Alignment focus = Alignment(0, -0.35);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final image = ClipRect(
      child: Transform.scale(
        scale: zoom,
        alignment: focus,
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: focus,
          cacheWidth:
              (media.size.width * zoom * media.devicePixelRatio).round(),
          semanticLabel: 'Икона: $name',
          errorBuilder: (context, error, stack) => const SizedBox(),
        ),
      ),
    );
    final tag = heroTag;
    if (tag == null || MediaQuery.disableAnimationsOf(context)) return image;
    return Hero(tag: tag, child: image);
  }
}

/// The icon's fade: a light veil of the page colour at the top, for the
/// status bar and the back bar, clear through the middle, and the page
/// colour outright at the foot, where the title stands.
class _Fade extends StatelessWidget {
  const _Fade({required this.page});

  final Color page;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              page.withValues(alpha: 0.55),
              page.withValues(alpha: 0),
              page.withValues(alpha: 0),
              page.withValues(alpha: 0.85),
              page,
            ],
            stops: const [0, 0.2, 0.42, 0.74, 1],
          ),
        ),
      ),
    );
  }
}
