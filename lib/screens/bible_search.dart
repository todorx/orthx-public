import 'package:flutter/material.dart';

import '../models/bible.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../viewmodels/bible_viewmodel.dart';
import '../theme/skeleton.dart';
import 'bible_screen.dart' show BibleCopyrightNotice;

/// What the search sheet hands back: a verse to open.
typedef BibleSearchHit = Verse;

/// Opens the search as a full-height sheet over the Bible tab and resolves
/// with the verse that was tapped, or null when it is dismissed.
///
/// It is a sheet rather than a pushed page so that it stays over the tab: the
/// shell's capture protection follows the tab, and the results are Bible text.
/// The sheet carries the copyright notice itself, as the tab's own is covered.
Future<BibleSearchHit?> showBibleSearch(
  BuildContext context,
  BibleViewModel vm,
) {
  return showAppSheet<BibleSearchHit>(
    context: context,
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      // The handle and its spacing take about 36; the keyboard takes the
      // rest of what it covers.
      final height =
          media.size.height - media.padding.top - 36 - media.viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          height: height.clamp(200.0, double.infinity),
          child: _BibleSearch(
            vm: vm,
            onOpen: (verse) => Navigator.of(sheetContext).pop(verse),
          ),
        ),
      );
    },
  );
}

class _BibleSearch extends StatefulWidget {
  const _BibleSearch({required this.vm, required this.onOpen});

  final BibleViewModel vm;
  final ValueChanged<Verse> onOpen;

  @override
  State<_BibleSearch> createState() => _BibleSearchState();
}

class _BibleSearchState extends State<_BibleSearch> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.vm.searchQuery,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final vm = widget.vm;
        final books = {for (final b in vm.books) b.bookNumber: b};
        final query = vm.searchQuery.trim();
        final results = vm.searchResults;
        final Widget body;
        if (vm.isSearching) {
          body = const SingleChildScrollView(
            physics: NeverScrollableScrollPhysics(),
            child: SkeletonList(semanticLabel: 'Се бара…', count: 4),
          );
        } else if (results.isEmpty) {
          body = _Quiet(
            text:
                query.length >= 2
                    ? 'Нема пронајдено резултати'
                    : 'Започни со пребарување во целата Библија',
          );
        } else {
          body = ListView.separated(
            padding: const EdgeInsets.only(bottom: AppSpace.s),
            itemCount: results.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: SectionLabel('ПРОНАЈДЕНИ: ${results.length}'),
                );
              }
              final verse = results[i - 1];
              final name = books[verse.bookNumber]?.longName ?? 'Книга';
              final where = '$name ${verse.chapter}:${verse.verse}';
              return AppCard(
                onTap: () => widget.onOpen(verse),
                radius: AppRadius.row,
                padding: const EdgeInsets.all(AppSpace.l),
                semanticLabel: '$where. ${verse.text}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      where,
                      style: uiTextStyle(
                        AppType.body,
                        weight: 700,
                        color: c.primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      verse.text,
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: appTextStyle(
                        family: fontSerif,
                        size: 16,
                        height: 1.55,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SearchField(
              controller: _controller,
              onChanged: vm.search,
              onClear: () {
                _controller.clear();
                vm.clearSearch();
              },
            ),
            const SizedBox(height: AppSpace.l),
            Expanded(child: body),
            const BibleCopyrightNotice(),
          ],
        );
      },
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: uiTextStyle(AppType.body, color: c.muted),
          ),
        ],
      ),
    );
  }
}

/// A pill-shaped field on the chips' ground.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.only(left: AppSpace.l),
      decoration: BoxDecoration(
        color: c.chip,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 22, color: c.muted),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: uiTextStyle(AppType.body, color: c.ink),
              cursorColor: c.primary,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Внеси збор или реченица (мин. 2 букви)',
                hintStyle: uiTextStyle(AppType.body, color: c.muted),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder:
                (context, value, _) =>
                    value.text.isEmpty
                        ? const SizedBox(width: AppSpace.l)
                        : CircleIconButtonPlain(
                          icon: Icons.close,
                          label: 'Исчисти',
                          onTap: onClear,
                        ),
          ),
        ],
      ),
    );
  }
}

/// A bare icon button with a 48 px target and no border.
class CircleIconButtonPlain extends StatelessWidget {
  const CircleIconButtonPlain({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        scale: 0.9,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 20, color: context.colors.muted),
        ),
      ),
    );
  }
}
