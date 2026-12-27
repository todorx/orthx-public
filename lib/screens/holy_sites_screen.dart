import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../data/holy_sites_data.dart';
import '../data/holy_sites_more.dart';
import '../data/macedonia_outline.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/rubric.dart';
import 'calendar/row_card.dart';
import 'saints_screen.dart' show latinToCyrillic;

/// Gap kept between the border and the edge of the map, in points.
const double _mapPadding = 16;

/// Radius of a site's mark on screen, whatever the zoom.
const double _markRadius = 6;

/// How far from a mark a tap still counts as a tap on it, on screen.
const double _tapReach = kMinInteractiveDimension / 2;

final List<LatLng> _border = [
  for (final (lat, lon) in macedoniaBorder) LatLng(lat, lon),
];

/// The whole country, with a margin, as the map first shows it.
final CameraFit _wholeCountry = CameraFit.coordinates(
  coordinates: _border,
  padding: const EdgeInsets.all(_mapPadding),
);

/// Zoom a site found by search opens at: the village and its roads.
const double _siteZoom = 15;

/// From this zoom in, every monastery is shown; further out, only the
/// hand-picked major sites so city and region labels stay legible.
const double _allMonasteriesZoom = 9;

/// From this zoom in, every church is on the map; further out, only the
/// hand-picked sites and the monasteries, or the 2,000 village churches
/// would bury the country under marks.
const double _everyChurchZoom = 10;

/// The hand-picked sites first, so they win a tap on a shared spot.
final List<HolySite> _allSites = [...holySites, ...moreHolySites];

final List<HolySite> _monasterySites = [
  ...holySites,
  for (final site in moreHolySites)
    if (site.kind == HolySiteKind.monastery) site,
];

enum _MapDensity { overview, monasteries, all }

/// Opens [uri] in whatever app handles it, or says it could not.
Future<void> _launch(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  final opened = await launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(content: Text('На уредот нема апликација за мапи.')),
    );
  }
}

/// Whether the tile server can be reached: its name resolves. Cheaper than
/// fetching a tile, and needs no permission beyond the one the tiles do.
Future<bool> tileServerReachable() async {
  try {
    final found = await InternetAddress.lookup(
      'tiles.openfreemap.org',
    ).timeout(const Duration(seconds: 5));
    return found.isNotEmpty;
  } on Object {
    return false;
  }
}

/// Opens the system's own way to turn the internet on. On Android 10 and
/// later that is the internet panel, the sheet with the Wi-Fi and mobile data
/// switches; no app may switch them itself. iOS has no such sheet, so it gets
/// the app's page in Settings, which carries its mobile data switch.
Future<void> openInternetSettings() async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    await const MethodChannel(
      'orthx/connectivity',
    ).invokeMethod<bool>('openInternetPanel').catchError((_) => false);
  } else {
    await launchUrl(Uri.parse('app-settings:')).catchError((_) => false);
  }
}

/// OpenFreeMap's calm light style, and its dark one for the dark theme.
const String _lightStyleUri = 'https://tiles.openfreemap.org/styles/positron';
const String _darkStyleUri = 'https://tiles.openfreemap.org/styles/dark';

/// OpenFreeMap asks every app to identify itself by a name of its own.
String get _userAgent =>
    defaultTargetPlatform == TargetPlatform.android
        ? 'com.pravoslaven_kalendar'
        : 'com.todorx.orthx';

/// Reads a map style from OpenFreeMap; the style, its fonts and the recently
/// seen tiles are kept on the device. Places are labelled with their
/// Macedonian name wherever OpenStreetMap has one („Скопје“, „Солун“).
Future<vt.Style> _readStyle(String uri) =>
    vt.StyleReader(
      uri: uri,
      headers: {'User-Agent': _userAgent},
      language: 'mk',
    ).read();

/// The style's theme under an id of its own. OpenFreeMap's styles carry no
/// name, so the package would give the light and the dark style the same id,
/// and the finished tiles it keeps on disk under that id would come back
/// drawn in the other theme's colours.
vt.Theme _themeFor(vt.Style style, String uri) =>
    vt.Theme(id: '${style.theme.id}|$uri', layers: style.theme.layers);

/// The monasteries and churches of Macedonia on an OpenFreeMap map.
///
/// The tiles come over the network; without it the map still shows the
/// border and every site. Directions are left to Google Maps or the phone's
/// own maps app.
class HolySitesScreen extends StatefulWidget {
  const HolySitesScreen({
    super.key,
    this.isOnline = tileServerReachable,
    this.readStyle = _readStyle,
  });

  static const Key mapKey = ValueKey('holy-sites-map');

  /// Whether the map's tiles can be fetched; a fake in tests.
  final Future<bool> Function() isOnline;

  /// Reads the OpenFreeMap vector style; replaceable in tests.
  final Future<vt.Style> Function(String uri) readStyle;

  @override
  State<HolySitesScreen> createState() => _HolySitesScreenState();
}

class _HolySitesScreenState extends State<HolySitesScreen>
    with WidgetsBindingObserver {
  final MapController _map = MapController();

  /// Null until checked. Offline, the map still shows the border and every
  /// site, but none of the roads and towns that make it a map.
  bool? _online;

  /// Bumped when the network comes back, so the tile layer is rebuilt and
  /// fetches again the tiles it gave up on.
  int _tileRound = 0;

  /// How many sites are shown at the current zoom.
  _MapDensity _density = _MapDensity.overview;

  /// The map's style, null until read, and while the network is out.
  vt.Style? _style;
  vt.Theme? _theme;
  String? _styleUri;
  bool _reading = false;
  bool _styleFailed = false;

  /// Reads the style for the current theme, once, unless it is already read.
  Future<void> _ensureStyle() async {
    final uri =
        Theme.of(context).brightness == Brightness.dark
            ? _darkStyleUri
            : _lightStyleUri;
    if (_reading || (_style != null && _styleUri == uri)) return;
    _reading = true;
    vt.Style? style;
    try {
      style = await widget.readStyle(uri);
    } on Object {
      style = null; // Offline or tile server unreachable: border & pins still show.
    }
    _reading = false;
    if (!mounted) {
      style?.dispose();
      return;
    }
    if (style == null) {
      if (!_styleFailed) setState(() => _styleFailed = true);
      return;
    }
    final old = _style;
    setState(() {
      _style = style;
      _theme = _themeFor(style!, uri);
      _styleUri = uri;
      _styleFailed = false;
    });
    old?.dispose();
    // The theme may have changed while reading.
    _ensureStyle();
  }

  void _retryStyle() {
    setState(() {
      _styleFailed = false;
      _tileRound++;
    });
    _ensureStyle();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureStyle();
  }

  List<HolySite> get _shown => switch (_density) {
    _MapDensity.overview => holySites,
    _MapDensity.monasteries => _monasterySites,
    _MapDensity.all => _allSites,
  };

  double get _markerRadius => switch (_density) {
    _MapDensity.overview => 4.5,
    _MapDensity.monasteries => 5.5,
    _MapDensity.all => _markRadius,
  };

  void _onMoved(MapCamera camera, bool _) {
    final density =
        camera.zoom >= _everyChurchZoom
            ? _MapDensity.all
            : camera.zoom >= _allMonasteriesZoom
            ? _MapDensity.monasteries
            : _MapDensity.overview;
    if (density != _density) setState(() => _density = density);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkOnline(askIfOffline: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _map.dispose();
    _style?.dispose();
    super.dispose();
  }

  /// Back from the internet panel or from Settings: look again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkOnline();
  }

  Future<void> _checkOnline({bool askIfOffline = false}) async {
    final online = await widget.isOnline();
    if (!mounted) return;
    setState(() {
      if (online && _online == false) _tileRound++;
      _online = online;
    });
    if (online) _ensureStyle();
    if (!online && askIfOffline) _askForInternet();
  }

  /// Asked once, when the map opens offline; after that the strip above the
  /// map offers the same button without interrupting.
  Future<void> _askForInternet() async {
    final turnOn = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            icon: const Icon(Icons.wifi_off_outlined),
            title: const Text('Нема интернет'),
            content: const Text(
              'Мапата ги презема улиците и градовите од интернет. Без него ќе ги '
              'видите само границата и манастирите, без патиштата до нив.\n\n'
              'Вклучете Wi-Fi или мобилен интернет.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Продолжи без'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Вклучи интернет'),
              ),
            ],
          ),
    );
    if (turnOn == true) await openInternetSettings();
  }

  /// Opens every site within reach of the tap; several when they overlap, as
  /// the churches of Ohrid do until the map is zoomed in.
  void _onTap(TapPosition tap, LatLng _) {
    final at = tap.relative;
    if (at == null) return;
    final camera = _map.camera;
    double away(HolySite site) =>
        (camera.latLngToScreenOffset(LatLng(site.lat, site.lon)) - at).distance;
    final near = [
      for (final site in _shown)
        if (away(site) <= _tapReach) site,
    ]..sort((a, b) => away(a).compareTo(away(b)));
    if (near.isNotEmpty) _showSites(near);
  }

  void _zoomBy(double step) =>
      _map.move(_map.camera.center, _map.camera.zoom + step);

  Future<void> _search() async {
    final site = await _showSiteSearch(context);
    if (site == null || !mounted) return;
    _map.move(LatLng(site.lat, site.lon), _siteZoom);
    _showSites([site]);
  }

  void _showSites(List<HolySite> sites) {
    showAppSheet<void>(
      context: context,
      builder:
          (sheetContext) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sites.length > 1) ...[
                SectionLabel('НА ОВА МЕСТО: ${sites.length}'),
                const SizedBox(height: AppSpace.m),
              ],
              for (final (i, site) in sites.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpace.s),
                _SiteCard(site: site),
              ],
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: Column(
          children: [
            PageTopBar(
              title: 'Светињи',
              backLabel: 'Назад',
              onBack: () => Navigator.of(context).pop(),
              trailing: CircleIconButton(
                icon: Icons.search,
                label: 'Пребарај',
                onTap: _search,
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder:
                    (context, box) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The legend and hint grow with the text; they scroll
                        // rather than take the map's room when it is huge.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: box.maxHeight * 0.45,
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              kPageMargin,
                              AppSpace.xs,
                              kPageMargin,
                              AppSpace.m,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  spacing: AppSpace.s,
                                  runSpacing: AppSpace.s,
                                  children: const [
                                    _LegendPill(
                                      kind: HolySiteKind.monastery,
                                      label: 'Манастир',
                                    ),
                                    _LegendPill(
                                      kind: HolySiteKind.church,
                                      label: 'Црква',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpace.m),
                                Text(
                                  'Допрете знак за името и насоки до него. '
                                  'Раширете со два прста за поблиску.',
                                  style: uiTextStyle(
                                    AppType.small,
                                    color: c.muted,
                                    height: 1.45,
                                  ),
                                ),
                                if (_online == false) ...[
                                  const SizedBox(height: AppSpace.m),
                                  const _OfflineCard(),
                                ],
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              kPageMargin,
                              0,
                              kPageMargin,
                              kPageMargin,
                            ),
                            child: _mapBox(c, dark),
                          ),
                        ),
                      ],
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The map in a rounded, clipped frame with a hairline.
  Widget _mapBox(AppColors c, bool dark) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.bigCard),
        border: Border.all(color: c.line),
      ),
      child: FlutterMap(
        key: HolySitesScreen.mapKey,
        mapController: _map,
        options: MapOptions(
          initialCameraFit: _wholeCountry,
          minZoom: 6,
          maxZoom: 18,
          backgroundColor: c.chip,
          // North stays up, so the map reads like the one on the wall.
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
          onTap: _onTap,
          onPositionChanged: _onMoved,
        ),
        children: [
          if (_style case final style?)
            vt.VectorTileLayer(
              key: ValueKey((_tileRound, _styleUri)),
              theme: _theme ?? style.theme,
              tileProviders: style.providers,
              rasterSources: style.rasterSources,
              sprites: style.sprites,
              glyphs: style.glyphs,
              diskCacheMaximumSizeInBytes: 50 * 1024 * 1024,
            ),
          PolygonLayer(
            polygons: [
              Polygon(
                points: _border,
                borderStrokeWidth: 2,
                borderColor: c.primaryText.withValues(alpha: 0.6),
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              for (final site in _shown)
                Marker(
                  point: LatLng(site.lat, site.lon),
                  width: kMinInteractiveDimension,
                  height: kMinInteractiveDimension,
                  // Taps reach the map's onTap, which also catches the
                  // neighbours; this is for a screen reader.
                  child: Semantics(
                    label: '${site.name}, ${site.place}',
                    button: true,
                    onTap: () => _showSites([site]),
                    child: CustomPaint(
                      painter: _MarkPainter(
                        site.kind,
                        c,
                        dark,
                        radius: _markerRadius,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapButton(
                    icon: Icons.add,
                    label: 'Зумирај',
                    onTap: () => _zoomBy(1),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  _MapButton(
                    icon: Icons.remove,
                    label: 'Одзумирај',
                    onTap: () => _zoomBy(-1),
                  ),
                  const SizedBox(height: AppSpace.s),
                  _MapButton(
                    icon: Icons.zoom_out_map,
                    label: 'Цела Македонија',
                    onTap: () => _map.fitCamera(_wholeCountry),
                  ),
                ],
              ),
            ),
          ),
          if (_styleFailed && _style == null && _online == true)
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.s),
                child: _TileRetryPill(onRetry: _retryStyle),
              ),
            ),
          _Attribution(onOpen: (uri) => _launch(context, uri)),
        ],
      ),
    );
  }
}

/// The credit OpenFreeMap asks for: its name, OpenMapTiles and OpenStreetMap,
/// each linked to its own page. It wraps as the text grows, which the
/// package's own widget does not.
class _Attribution extends StatelessWidget {
  const _Attribution({required this.onOpen});

  final void Function(Uri) onOpen;

  static final _links = <(String, Uri)>[
    ('OpenFreeMap', Uri.https('openfreemap.org')),
    ('© OpenMapTiles', Uri.https('openmaptiles.org')),
    (
      'Data from OpenStreetMap',
      Uri.https('www.openstreetmap.org', '/copyright'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.bottomRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
        decoration: BoxDecoration(
          color: c.surface.withValues(alpha: 0.85),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(AppRadius.row),
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.end,
          children: [
            for (final (label, uri) in _links)
              Semantics(
                link: true,
                label: label,
                excludeSemantics: true,
                onTap: () => onOpen(uri),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () => onOpen(uri),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: AppSize.touch),
                    child: Center(
                      widthFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.xs,
                        ),
                        child: Text(
                          label,
                          style: uiTextStyle(
                            AppType.caption,
                            color: c.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Quiet pill over the map when the device looks online but OpenFreeMap tiles
/// failed to load, letting the user retry without leaving the map.
class _TileRetryPill extends StatelessWidget {
  const _TileRetryPill({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.line),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpace.m, right: AppSpace.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'Мапата не се вчита',
                style: uiTextStyle(AppType.caption, color: c.inkSecondary),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Semantics(
              button: true,
              label: 'Обиди се повторно',
              excludeSemantics: true,
              onTap: onRetry,
              child: Pressable(
                onTap: onRetry,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSize.touch,
                    minHeight: AppSize.touch,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s,
                      ),
                      child: Text(
                        'Повтори',
                        style: uiTextStyle(
                          AppType.caption,
                          weight: 700,
                          color: c.primaryText,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round button floating on the map: the one place, with the switch knob,
/// where a soft shadow is allowed.
class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: CircleIconButton(icon: icon, label: label, onTap: onTap),
    );
  }
}

/// The marks' colours: the monasteries' red (the lighter one on a dark map,
/// as for red text) and the churches' ink, on a ring of the card colour so
/// they stand off the tiles.
({Color fill, Color ring}) _markColors(
  AppColors c,
  bool dark,
  HolySiteKind kind,
) => (
  fill: switch (kind) {
    HolySiteKind.monastery => dark ? c.primaryText : c.primary,
    HolySiteKind.church => c.ink,
  },
  ring: c.surface,
);

/// A quiet pill naming one kind of mark.
class _LegendPill extends StatelessWidget {
  const _LegendPill({required this.kind, required this.label});

  final HolySiteKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.m,
        vertical: AppSpace.s,
      ),
      decoration: BoxDecoration(
        color: c.chip,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size.square(20),
              painter: _MarkPainter(kind, c, dark),
            ),
          ),
          const SizedBox(width: AppSpace.s),
          Flexible(
            child: Text(
              label,
              style: uiTextStyle(
                AppType.small,
                weight: 600,
                color: c.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The strip shown while the tiles cannot be fetched: what is missing, and
/// the way to the system's internet settings.
class _OfflineCard extends StatelessWidget {
  const _OfflineCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      radius: AppRadius.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(Icons.wifi_off_outlined, size: 22, color: c.muted),
              ),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Text(
                  'Нема интернет: мапата е без улици.',
                  style: uiTextStyle(AppType.body, color: c.ink, height: 1.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.m),
          PillButton(
            label: 'Вклучи',
            tone: PillTone.secondary,
            icon: Icons.settings_outlined,
            expand: false,
            onPressed: openInternetSettings,
          ),
        ],
      ),
    );
  }
}

/// Lower case, letters and digits only, so „Св. Наум“ answers to "св наум".
String _plain(String s) =>
    s
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .trim();

/// The sites whose name or place has every word of [query]. Latin letters
/// read as Cyrillic: "negotino" finds Неготино.
List<HolySite> _sitesFor(String query) {
  final words = _plain(latinToCyrillic(query)).split(' ');
  return [
    for (final site in _allSites)
      if (words.every(_plain('${site.name} ${site.place}').contains)) site,
  ];
}

/// "Манастир" or "Црква", and the place after a dot where there is one.
String _kindAndPlace(HolySite site) {
  final kind = switch (site.kind) {
    HolySiteKind.monastery => 'Манастир',
    HolySiteKind.church => 'Црква',
  };
  return site.place.isEmpty ? kind : '$kind · ${site.place}';
}

/// Opens the search as a full-height sheet over the map and resolves with the
/// site that was tapped, or null when it is dismissed.
Future<HolySite?> _showSiteSearch(BuildContext context) {
  return showAppSheet<HolySite>(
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
          child: _SiteSearch(
            onOpen: (site) => Navigator.of(sheetContext).pop(site),
          ),
        ),
      );
    },
  );
}

class _SiteSearch extends StatefulWidget {
  const _SiteSearch({required this.onOpen});

  final ValueChanged<HolySite> onOpen;

  @override
  State<_SiteSearch> createState() => _SiteSearchState();
}

class _SiteSearchState extends State<_SiteSearch> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final found = _sitesFor(_query);
    final Widget body =
        found.isEmpty
            ? Center(
              child: Text(
                'Нема такво место на мапата.',
                textAlign: TextAlign.center,
                style: uiTextStyle(AppType.body, color: c.muted),
              ),
            )
            // Built as it scrolls: the full list runs past two thousand.
            : ListView.separated(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: AppSpace.s),
              itemCount: found.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s),
              itemBuilder: (context, i) {
                final site = found[i];
                return RowCard(
                  onTap: () => widget.onOpen(site),
                  radius: AppRadius.row,
                  leading: ExcludeSemantics(
                    child: CustomPaint(
                      size: const Size.square(28),
                      painter: _MarkPainter(site.kind, c, dark),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        site.name,
                        style: headingTextStyle(
                          AppType.body + 1,
                          height: 1.3,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _kindAndPlace(site),
                        style: uiTextStyle(AppType.small, color: c.muted),
                      ),
                    ],
                  ),
                );
              },
            );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSearchField(
          controller: _controller,
          autofocus: true,
          hint: 'Манастир, црква или место',
          onChanged: (value) => setState(() => _query = value),
          onClear: () {
            _controller.clear();
            setState(() => _query = '');
          },
        ),
        const SizedBox(height: AppSpace.l),
        Expanded(child: body),
      ],
    );
  }
}

/// A site in the sheet, as a card of its own: its name, what and where it is,
/// and the way there.
class _SiteCard extends StatelessWidget {
  const _SiteCard({required this.site});

  final HolySite site;

  /// Google Maps opens straight on the route from where the phone is; it
  /// falls back to the browser when the app is not installed.
  Uri get _directions => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '${site.lat},${site.lon}',
  });

  /// The phone's default maps app, or a chooser when there are several.
  Uri get _defaultMaps {
    final at = '${site.lat},${site.lon}';
    return defaultTargetPlatform == TargetPlatform.iOS
        ? Uri.https('maps.apple.com', '/', {'daddr': at, 'q': site.name})
        : Uri.parse('geo:$at?q=$at(${Uri.encodeComponent(site.name)})');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              site.name,
              style: headingTextStyle(20, height: 1.25, color: c.ink),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          IconLabel(
            icon: switch (site.kind) {
              HolySiteKind.monastery => AppIcons.monastery,
              HolySiteKind.church => AppIcons.church,
            },
            color: c.muted,
            child: Text(
              _kindAndPlace(site),
              style: uiTextStyle(AppType.small, color: c.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: AppSpace.l),
          PillButton(
            label: 'Насоки',
            icon: Icons.directions,
            onPressed: () => _launch(context, _directions),
          ),
          const SizedBox(height: AppSpace.s),
          PillButton(
            label: 'Отвори во Мапи',
            tone: PillTone.secondary,
            icon: Icons.map_outlined,
            onPressed: () => _launch(context, _defaultMaps),
          ),
        ],
      ),
    );
  }
}

/// A monastery's round mark or a church's diamond, on a ring of the card
/// colour so it stands off the tiles. They differ in shape and in colour.
class _MarkPainter extends CustomPainter {
  _MarkPainter(this.kind, this.colors, this.dark, {this.radius = _markRadius});

  final HolySiteKind kind;
  final AppColors colors;
  final bool dark;
  final double radius;

  void _mark(Canvas canvas, Offset at, double radius, Paint paint) {
    switch (kind) {
      case HolySiteKind.monastery:
        canvas.drawCircle(at, radius, paint);
      case HolySiteKind.church:
        final r = radius * 1.25;
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy - r)
            ..lineTo(at.dx + r, at.dy)
            ..lineTo(at.dx, at.dy + r)
            ..lineTo(at.dx - r, at.dy)
            ..close(),
          paint,
        );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    final (:fill, :ring) = _markColors(colors, dark, kind);
    _mark(canvas, at, radius + 1.5, Paint()..color = ring);
    _mark(canvas, at, radius, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.kind != kind ||
      old.colors != colors ||
      old.dark != dark ||
      old.radius != radius;
}
