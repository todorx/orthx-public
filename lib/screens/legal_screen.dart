import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';

/// The asset the privacy policy is shown from. It is the file in `docs/`
/// itself (listed under assets in pubspec.yaml), so there is one text, not a
/// copy that could drift from the one published at the public URL.
const String kPrivacyPolicyAsset = 'docs/PRIVACY_POLICY.md';

/// The terms of service, likewise.
const String kTermsOfServiceAsset = 'docs/TERMS_OF_SERVICE.md';

/// The per-icon credits, likewise.
const String kIconCreditsAsset = 'docs/ICON_CREDITS.md';

/// Opens [url] in the browser (or the mail app for `mailto:`). Quietly does
/// nothing when nothing can open it.
Future<void> openExternalLink(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    // No browser or mail app: there is nothing more to do.
  }
}

/// A markdown document from the app's assets under the app's own top bar.
/// Used for the privacy policy and the terms, each of which holds a
/// Macedonian part and then an English one.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.asset,
    this.bundle,
  });

  final String title;
  final String asset;

  /// Where to read the asset from; the app's bundle when null.
  final AssetBundle? bundle;

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  late final Future<String> _text = (widget.bundle ?? rootBundle).loadString(
    widget.asset,
    cache: false,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: Column(
          children: [
            PageTopBar(
              title: widget.title,
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: FutureBuilder<String>(
                future: _text,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(kPageMargin),
                        child: Text(
                          'Текстот не може да се прикаже.',
                          style: uiTextStyle(AppType.body, color: c.muted),
                        ),
                      ),
                    );
                  }
                  if (!snapshot.hasData) return const SizedBox.shrink();
                  return Markdown(
                    data: snapshot.data!,
                    padding: const EdgeInsets.fromLTRB(
                      kPageMargin,
                      AppSpace.s,
                      kPageMargin,
                      AppSpace.xxxl,
                    ),
                    styleSheet: legalMarkdownStyle(context),
                    onTapLink: (text, href, title) {
                      if (href != null) openExternalLink(href);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The app's type and colours for a markdown document: Lora headings, Manrope
/// text, the theme's ink on its page (so it reads in the dark theme too), and
/// a table with hairline borders whose columns share the width.
MarkdownStyleSheet legalMarkdownStyle(BuildContext context) {
  final c = context.colors;
  final body = uiTextStyle(AppType.body, height: 1.55, color: c.ink);
  TextStyle heading(double size) =>
      headingTextStyle(size, height: 1.3, color: c.ink);
  return MarkdownStyleSheet(
    p: body,
    pPadding: const EdgeInsets.only(bottom: AppSpace.xs),
    h1: heading(AppType.headline),
    h1Padding: const EdgeInsets.only(top: AppSpace.m),
    h2: heading(AppType.title),
    h2Padding: const EdgeInsets.only(top: AppSpace.l),
    h3: heading(AppType.lead),
    h3Padding: const EdgeInsets.only(top: AppSpace.m),
    strong: body.copyWith(fontWeight: FontWeight.w700),
    em: body.copyWith(fontStyle: FontStyle.italic),
    a: body.copyWith(
      color: c.primaryText,
      decoration: TextDecoration.underline,
      decorationColor: c.primaryText,
    ),
    listBullet: body,
    listIndent: AppSpace.xxl,
    code: uiTextStyle(
      AppType.small,
      color: c.ink,
    ).copyWith(backgroundColor: c.chip),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: c.lineStrong)),
    ),
    tableHead: uiTextStyle(AppType.small, weight: 700, color: c.ink),
    tableBody: uiTextStyle(AppType.small, height: 1.45, color: c.ink),
    tableBorder: TableBorder.all(color: c.line),
    tableColumnWidth: const FlexColumnWidth(),
    tableCellsPadding: const EdgeInsets.all(AppSpace.s),
  );
}
