#!/usr/bin/env bash
# Exports the public source tree: the current HEAD without the content that is
# not ours to publish, with placeholders in its place.
#
#   tool/make_public_source.sh [--force] [--no-verify] TARGET_DIR
#
# - Uses `git archive HEAD`, so uncommitted changes and history are left out.
# - Refuses to write into a non-empty TARGET_DIR unless --force, which empties
#   it first; running it twice with --force gives the same tree.
# - Removes the restricted files, puts the stubs from tool/public_stubs/ in
#   their place, cuts the feast-name table, drops the tests that need the real
#   content, and prepends a note to README.md. docs/OPEN_SOURCE.md says what
#   is replaced and why.
# - Then checks for leaks: it samples phrases from the real files in this
#   checkout and greps the exported tree for them (--no-verify skips that).
#
# Needs git, tar, python3; the leak check also uses sqlite3 and dart to read
# the Bible, and says so if either is missing.
set -euo pipefail

FORCE=0
VERIFY=1
TARGET=""
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    --no-verify) VERIFY=0 ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
    -*) echo "unknown option: $arg" >&2; exit 64 ;;
    *) [ -z "$TARGET" ] && TARGET="$arg" || { echo "one target only" >&2; exit 64; } ;;
  esac
done
[ -n "$TARGET" ] || { echo "usage: $0 [--force] [--no-verify] TARGET_DIR" >&2; exit 64; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
git rev-parse --git-dir >/dev/null 2>&1 || { echo "not inside the git checkout" >&2; exit 1; }

mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"
case "$TARGET" in
  /|"$HOME"|"$ROOT") echo "refusing to use $TARGET as the target" >&2; exit 1 ;;
esac
case "$ROOT" in
  "$TARGET"/*) echo "refusing: the target contains this checkout" >&2; exit 1 ;;
esac

if [ -n "$(ls -A "$TARGET")" ]; then
  if [ "$FORCE" -ne 1 ]; then
    echo "$TARGET is not empty; use --force to replace its contents" >&2
    exit 1
  fi
  # Everything, dotfiles included, but never the directory itself.
  find "$TARGET" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
fi

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  echo "warning: uncommitted changes are not exported (only HEAD is)" >&2
fi

git archive HEAD | tar -x -C "$TARGET"
echo "exported $(git rev-parse --short HEAD) to $TARGET"

# ---- 1. Restricted content: removed outright --------------------------------
REMOVE=(
  # Replaced by stubs below.
  assets/data/saints.json
  assets/data/orthocal_lectionary_slavic.json
  assets/db/mk_bible.dat
  lib/data/prayers_data.dart
  # The data the saints dataset and the Bible were built from, and the
  # scripts that join them (their alias tables are MPC names).
  tool/data/sources
  tool/data/static_saints.json
  tool/data/lectionary_fallback.json
  tool/build_saints.py
  tool/update_mpc_data.py
  tool/lives_progress.py
  # Review material: quotes lives, and records progress on them.
  docs/review
  docs/reviewed_lives.txt
  RECOVERY-NOTES.md
  # Snapshots of the real calendar and lives.
  test/fixtures
  # Private: request letters, the tester invite, store listing material and
  # screenshots (they show restricted content), and local tool settings.
  'docs/Барање-МПЦ.docx'
  'docs/Барање-МПЦ-официјално.docx'
  docs/tester-invite.html
  docs/app-store
  .claude
  .persona-testers
  .graphifyignore
  graphify-out
  CLAUDE.md
)
for path in "${REMOVE[@]}"; do rm -rf "${TARGET:?}/$path"; done

# ---- 2. Stubs ---------------------------------------------------------------
STUBS="$TARGET/tool/public_stubs"
for f in assets/data/saints.json assets/data/orthocal_lectionary_slavic.json \
         assets/db/mk_bible.dat lib/data/prayers_data.dart; do
  mkdir -p "$TARGET/$(dirname "$f")"
  cp "$STUBS/$f" "$TARGET/$f"
done
cp "$STUBS/stub_bible.sql" "$TARGET/tool/stub_bible.sql"
rm -rf "$STUBS"

# ---- 3. The Macedonian feast-name table: cut to one entry -------------------
python3 -I - "$TARGET/lib/data/mk_feast_names.dart" <<'PY'
import re, sys
path = sys.argv[1]
src = open(path, encoding='utf-8').read()
head = 'static const Map<String, String> _names = {'
i = src.index(head) + len(head)
j = src.index('\n  };', i)
stub = ("\n    // Placeholder: the real table is not part of the public source.\n"
        "    'placeholder feast': 'Placeholder feast',")
open(path, 'w', encoding='utf-8').write(src[:i] + stub + src[j:])
PY

# ---- 4. Tests that need the real content ------------------------------------
# Each of these asserts on the real saints, lives, lectionary or prayers (or
# loads a fixture of them), and cannot pass against placeholders.
DROP_TESTS=(
  accessibility_test.dart
  feast_of_the_day_test.dart
  home_shell_test.dart
  lives_text_test.dart
  saint_icons_test.dart
  day_screen_test.dart
  liturgical_week_test.dart
  liturgy_readings_test.dart
  macedonian_saints_test.dart
  mpc_alignment_test.dart
  mpc_headings_test.dart
  mpc_lives_test.dart
  petka_test.dart
  prayers_screen_test.dart
  review_fixes_test.dart
  saint_dialog_test.dart
  saints_dataset_test.dart
  saints_screen_test.dart
)
for t in ${DROP_TESTS[@]+"${DROP_TESTS[@]}"}; do rm -f "$TARGET/test/$t"; done

# ---- 5. README note ---------------------------------------------------------
NOTE='> **Public source.** This is the program code of Православен календар,
> released under the GNU GPLv3 with an additional permission for the Apple App
> Store (see `LICENSE` and `LICENSE_APPLE_APP_STORE.md`). The Bible text, the
> calendar and saints data, the saints'"'"' lives, the lectionary and the prayer
> texts are **not** included: they belong to others and are replaced here by
> small placeholders, so the app builds and runs but shows sample content
> only. Read `docs/OPEN_SOURCE.md` before building.
'
{ printf '%s\n' "$NOTE"; cat "$TARGET/README.md"; } > "$TARGET/README.md.new"
mv "$TARGET/README.md.new" "$TARGET/README.md"

for f in LICENSE LICENSE_APPLE_APP_STORE.md docs/OPEN_SOURCE.md; do
  [ -f "$TARGET/$f" ] || { echo "missing $f in the export" >&2; exit 1; }
done

# ---- 6. Leak check ----------------------------------------------------------
if [ "$VERIFY" -eq 1 ]; then
  WORK="$(mktemp -d)"
  trap 'rm -rf "$WORK"' EXIT
  SAMPLES="$WORK/samples.txt"

  # Phrases from the real files in this checkout.
  python3 -I - "$ROOT" "$SAMPLES" <<'PY'
import json, re, sys
root, out = sys.argv[1], sys.argv[2]
phrases = []

def spread(items, n):
    items = [s for s in items if s]
    step = max(1, len(items) // n)
    return items[::step][:n]

def sentences(text):
    parts = re.split(r'(?<=[.!?;])\s+|\n+', text)
    return [p.strip() for p in parts if 40 <= len(p.strip()) <= 110]

d = json.load(open(f'{root}/assets/data/saints.json', encoding='utf-8'))
lives = []
for s in d['saints']:
    for key in ('life', 'troparion', 'kontakion', 'lesson'):
        lives += sentences(s.get(key) or '')
    if s.get('page'):
        lives += sentences(s['page'].get('life', ''))
for f in d['feasts']:
    lives += sentences(f.get('life') or '')
phrases += spread(lives, 120)

lect = json.load(open(f'{root}/assets/data/orthocal_lectionary_slavic.json', encoding='utf-8'))
strings = []
for rows in (lect['p'], lect['d'], lect['c']):
    for row in rows:
        strings += [c for c in row if isinstance(c, str) and len(c) >= 22]
phrases += spread(strings, 40)

prayers = open(f'{root}/lib/data/prayers_data.dart', encoding='utf-8').read()
quoted = re.findall(r"'([^'\n]{40,})", prayers)
phrases += spread([q.replace('\\n', '') for q in quoted], 40)

feast = open(f'{root}/lib/data/mk_feast_names.dart', encoding='utf-8').read()
table = feast[feast.index('_names = {'):feast.index('_notKept')]
phrases += spread(re.findall(r"'([^'\n]*[А-Яа-я][^'\n]{18,})'", table), 25)

# A phrase that also stands in code that is kept (a generic label such as
# "Црковна Нова година") proves nothing, so leave it out of the sample.
import glob
kept_code = ''
for f in glob.glob(f'{root}/lib/**/*.dart', recursive=True):
    if not f.endswith('/prayers_data.dart'):
        kept_code += open(f, encoding='utf-8').read()
# mk_feast_names.dart stays, minus the table that is cut.
kept_code = kept_code.replace(table, '')

seen, kept = set(), []
for p in phrases:
    p = p.strip()
    if p and p not in seen and p not in kept_code:
        seen.add(p); kept.append(p)
open(out, 'w', encoding='utf-8').write('\n'.join(kept) + '\n')
PY

  # Bible verses: unscramble the real database and sample its verses.
  if command -v sqlite3 >/dev/null && command -v dart >/dev/null; then
    ( cd "$ROOT" && dart run tool/bible_cipher.dart assets/db/mk_bible.dat "$WORK/bible.db" >/dev/null 2>&1 )
    sqlite3 "$WORK/bible.db" \
      "SELECT substr(text, 1, 70) FROM verses WHERE length(text) > 60 AND (rowid % 300) = 7;" \
      | sed 's/<[^>]*>//g' >> "$SAMPLES"
    sqlite3 "$WORK/bible.db" "SELECT introduction FROM introductions;" >/dev/null 2>&1 || true
  else
    echo "warning: sqlite3 or dart missing; Bible verses were not sampled" >&2
  fi

  grep . "$SAMPLES" > "$SAMPLES.clean"
  total="$(wc -l < "$SAMPLES.clean" | tr -d ' ')"
  hits=0
  # One pass over the tree: any sampled phrase that appears is printed.
  found="$(grep -rhoF --binary-files=text -f "$SAMPLES.clean" "$TARGET" || true)"
  if [ -n "$found" ]; then
    printf 'LEAK: %s\n' "$found" >&2
    hits=$((hits + $(printf '%s\n' "$found" | wc -l)))
  fi

  # No removed file may survive byte for byte under another name.
  find "$TARGET" -type f -exec shasum -a 256 {} + | cut -d' ' -f1 | sort -u > "$WORK/target.sha"
  for path in "${REMOVE[@]}"; do
    for f in $(git -c core.quotepath=false ls-tree -r HEAD --name-only -- "$path"); do
      sum="$(git cat-file blob "HEAD:$f" | shasum -a 256 | cut -d' ' -f1)"
      if grep -q "^$sum" "$WORK/target.sha"; then
        echo "LEAK: a copy of $f is in the export" >&2
        hits=$((hits + 1))
      fi
    done
  done

  if [ "$hits" -gt 0 ]; then
    echo "leak check FAILED: $hits hit(s) out of $total sampled phrases" >&2
    exit 2
  fi
  echo "leak check passed: $total sampled phrases, none found in the export"
fi
echo "done. Next: cd $TARGET && flutter pub get && flutter analyze && flutter test"
