"""Generates lib/data/holy_sites_more.dart from Wikidata (CC0).

Every Orthodox church and monastery in North Macedonia that Wikidata gives a
location: about 2,300, nearly all with a Macedonian name and an article on
mk.wikipedia. The hand-picked list in holy_sites_data.dart stays as it is;
anything here within 500 m of one of those is taken to be the same place and
left out.

Kept: items whose religion is the Macedonian Orthodox Church, Eastern
Orthodoxy, or not stated. Left out: Catholic (Roman and Greek Catholic),
Protestant and Serbian Orthodox items, ruins of early Christian basilicas,
memorials that are not churches, and anything whose point falls outside the
state border (the map's test requires every site inside it).

"Not stated" is the loophole: a Catholic church with no religion on its item
slips past the religion check, so the diocese is checked too, and EXCLUDED
names the ones neither check catches.

    python tool/gen_holy_sites.py
"""

import json
import math
import re
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'lib' / 'data' / 'holy_sites_more.dart'

QUERY = """
SELECT ?item ?mk ?coord ?type ?religion ?diocese ?placeMk WHERE {
  VALUES ?cls { wd:Q44613 wd:Q16970 wd:Q2977 wd:Q108325 wd:Q1129743 }
  ?item wdt:P17 wd:Q221; wdt:P31 ?type; wdt:P625 ?coord.
  ?type wdt:P279* ?cls.
  ?item rdfs:label ?mk FILTER(LANG(?mk)="mk")
  OPTIONAL { ?item wdt:P140 ?religion }
  OPTIONAL { ?item wdt:P708 ?diocese }
  OPTIONAL { ?item wdt:P131 ?place. ?place rdfs:label ?placeMk FILTER(LANG(?placeMk)="mk") }
}
"""

ORTHODOX = {'Q906685', 'Q3333484', 'Q35032'}
MONASTERY_TYPES = {'Q44613'}
NOT_A_PARISH = re.compile(
    r'католич|евангел|методист|адвентист|базилика|епископија|костурница|'
    r'пресвето срце|тереза', re.I)

# Dioceses (P708) of the Catholic Church: the Roman Catholic Diocese of Skopje
# and the Macedonian Greek Catholic Eparchy of Strumica-Skopje. Their churches
# are Catholic whatever the item's religion says, and often it says nothing.
CATHOLIC_DIOCESES = {'Q876625', 'Q352304'}

# Items that are not Orthodox and that neither the religion, the diocese nor
# the name gives away. Each was checked against the Commons category
# "Church buildings of the Macedonian Greek Catholic Church" or the diocese's
# own parish list.
EXCLUDED = {
    'Q141667844',  # Chapel of St. Mary of Nazareth, Radovo (Greek Catholic)
    'Q107288458',  # Sts. Peter and Paul, Gevgelija (Greek Catholic)
}


def fetch():
    url = 'https://query.wikidata.org/sparql?' + urllib.parse.urlencode(
        {'query': QUERY})
    req = urllib.request.Request(url, headers={
        'Accept': 'application/sparql-results+json',
        'User-Agent': 'orthx-holy-sites/1.0 (todorovski@todorx.dev)',
    })
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.load(r)['results']['bindings']


def ring(name):
    """A (lat, lon) list out of macedonia_outline.dart."""
    text = (ROOT / 'lib' / 'data' / 'macedonia_outline.dart').read_text(
        encoding='utf-8')
    body = text.split(f'const List<(double, double)> {name} = [', 1)[1]
    body = body.split('];', 1)[0]
    return [(float(a), float(b))
            for a, b in re.findall(r'\(([-\d.]+), ([-\d.]+)\)', body)]


def inside(poly, lat, lon):
    hit = False
    j = len(poly) - 1
    for i in range(len(poly)):
        yi, xi = poly[i]
        yj, xj = poly[j]
        if (yi > lat) != (yj > lat) and \
                lon < (xj - xi) * (lat - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def km(a, b):
    dlat = math.radians(b[0] - a[0])
    dlon = math.radians(b[1] - a[1]) * math.cos(math.radians(a[0]))
    return 6371 * math.hypot(dlat, dlon)


def curated():
    text = (ROOT / 'lib' / 'data' / 'holy_sites_data.dart').read_text(
        encoding='utf-8')
    return [(float(a), float(b)) for a, b in re.findall(
        r'HolySiteKind\.\w+, ([-\d.]+), ([-\d.]+)\)', text)]


def dart(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'") + "'"


def main():
    items = {}
    for r in fetch():
        q = r['item']['value'].rsplit('/', 1)[1]
        it = items.setdefault(q, {'types': set(), 'rel': set(),
                                  'dio': set(), 'places': set()})
        it.setdefault('mk', r['mk']['value'])
        it.setdefault('coord', r['coord']['value'])
        it['types'].add(r['type']['value'].rsplit('/', 1)[1])
        if 'religion' in r:
            it['rel'].add(r['religion']['value'].rsplit('/', 1)[1])
        if 'diocese' in r:
            it['dio'].add(r['diocese']['value'].rsplit('/', 1)[1])
        if 'placeMk' in r:
            it['places'].add(r['placeMk']['value'])

    border = ring('macedoniaBorder')
    known = curated()
    rows = []
    for q, it in sorted(items.items()):
        if it['rel'] and not it['rel'] & ORTHODOX:
            continue
        if it['dio'] & CATHOLIC_DIOCESES or q in EXCLUDED:
            continue
        label = it['mk'].strip()
        if NOT_A_PARISH.search(label):
            continue
        m = re.match(r'Point\(([-\d.]+) ([-\d.]+)\)', it['coord'])
        if not m:
            continue
        lon, lat = float(m.group(1)), float(m.group(2))
        if not inside(border, lat, lon):
            continue
        if any(km((lat, lon), k) < 0.5 for k in known):
            continue
        # "Црква „Св. Ѓорѓи“ - Курија": the name, then the village.
        name, _, place = label.rpartition(' - ')
        if not name:
            name, place = label, ''
        if not place:
            towns = sorted(p.replace('Општина ', '') for p in it['places'])
            place = towns[0] if towns else ''
        monastery = bool(it['types'] & MONASTERY_TYPES) or \
            'манастир' in name.lower()
        rows.append((name.strip(), place.strip(), monastery,
                     round(lat, 5), round(lon, 5)))

    rows.sort(key=lambda r: (r[1], r[0]))
    lines = [
        '// GENERATED by tool/gen_holy_sites.py from Wikidata (CC0) -- do not',
        '// edit by hand. Re-run the script to refresh it.',
        '',
        "import 'holy_sites_data.dart';",
        '',
        '/// Every other Orthodox church and monastery Wikidata places in',
        '/// North Macedonia. Shown once the map is zoomed in past the',
        '/// country view, where the hand-picked list stands alone.',
        'const List<HolySite> moreHolySites = [',
    ]
    for name, place, monastery, lat, lon in rows:
        kind = 'monastery' if monastery else 'church'
        lines.append(f'  HolySite({dart(name)}, {dart(place)}, '
                     f'HolySiteKind.{kind}, {lat}, {lon}),')
    lines.append('];')
    OUT.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print(f'{len(rows)} sites written to {OUT.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
