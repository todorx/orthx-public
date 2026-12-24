#!/usr/bin/env bash
# Rebuilds the RHVoice engine vendored in ios/ThirdParty/RHVoice-spm and the
# Macedonian voice data bundled in ios/Runner/RHVoiceData, from the upstream
# commits pinned below. Needs git, Xcode and a network connection.
#
#   tool/vendor_rhvoice.sh
#
# Why vendored rather than a remote Swift package: RHVoice-spm takes RHVoice
# as a git submodule, and RHVoice carries every one of its ~70 voices, its
# languages and the whole of Unicode CLDR (about 800 MB) as submodules of its
# own. Swift Package Manager always checks submodules out recursively, so a
# package dependency on RHVoice-spm downloads well over a gigabyte on every
# fresh checkout or CI run. This script takes only what the iOS build
# compiles: RHVoice-spm's Package.swift and Sources unchanged, RHVoice's
# synthesis sources, and the Boost headers those sources include (found by
# building once and reading the compiler's dependency files).
#
# The voice files are copied byte for byte: Suze is CC BY-NC-ND 4.0, so it is
# never modified. Only the 24 kHz folder of the two Suze ships.
set -euo pipefail

SPM_URL=https://github.com/IhorShevchuk/RHVoice-spm
SPM_TAG=1.18.3
SPM_COMMIT=5af02e4af71662e50f68324c021e88285266efe7
# What RHVoice-spm 1.18.3 pins its RHVoice submodule to (RHVoice 1.18.3).
RHVOICE_COMMIT=fc0040f80740bb1ebbc0b7bf32e530b6afaedbec
# What that RHVoice commit pins data/languages/Macedonian to.
MACEDONIAN_COMMIT=e9473cbddaadb82e84780a18fd1d5ae70fee954b
SUZE_URL=https://github.com/RHVoice/suze-mkd
# The head of suze-mkd, and what RHVoice pins data/voices/suze to.
SUZE_COMMIT=8190045a74ebde4674e37ea3b01846908f1b5a4d
SUZE_RATE=24000

# The Boost libraries RHVoice-spm's Package.swift puts on the header path.
BOOST_LIBS="algorithm align array assert bind concept_check config container
container_hash core date_time detail exception function integer interprocess
intrusive io iterator json lexical_cast move mp11 mpl nowide numeric_conversion
optional predef preprocessor range smart_ptr static_assert system
throw_exception tokenizer tuple type_index type_traits unordered utility
variant2 winapi"

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

expect_commit() {
  local dir=$1 want=$2 got
  got=$(git -C "$dir" rev-parse HEAD)
  if [ "$got" != "$want" ]; then
    echo "$dir is at $got, expected $want" >&2
    exit 1
  fi
}

echo "Fetching RHVoice-spm $SPM_TAG"
git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$SPM_TAG" "$SPM_URL" "$work/spm"
expect_commit "$work/spm" "$SPM_COMMIT"
git -C "$work/spm" submodule --quiet update --init --depth 1 RHVoice/RHVoice
rhvoice="$work/spm/RHVoice/RHVoice"
expect_commit "$rhvoice" "$RHVOICE_COMMIT"

echo "Fetching the Boost headers and the Macedonian language data"
paths=(data/languages/Macedonian)
for lib in $BOOST_LIBS; do paths+=("external/libs/boost/libs/$lib"); done
git -C "$rhvoice" submodule --quiet update --init --depth 1 --jobs 8 -- "${paths[@]}"
expect_commit "$rhvoice/data/languages/Macedonian" "$MACEDONIAN_COMMIT"

echo "Building once for iOS and the Simulator to find the headers in use"
# -H lists every header as it is opened. The compiler's .d files are not
# enough: they leave out what a header marked as a system header includes,
# and several Boost headers mark themselves so.
for destination in 'generic/platform=iOS' 'generic/platform=iOS Simulator'; do
  (cd "$work/spm" && xcodebuild -scheme RHVoiceObjC \
    -destination "$destination" -configuration Release \
    -derivedDataPath "$work/derived" 'OTHER_CFLAGS=$(inherited) -H' \
    build >>"$work/build.log" 2>&1) || {
    tail -40 "$work/build.log" >&2
    exit 1
  }
done
{
  find "$work/derived" -name '*.d' -exec cat {} + | tr ' \\' '\n\n'
  sed -n 's/^\.\.* //p' "$work/build.log"
} |
  sed -n 's|^.*/spm/\(RHVoice/RHVoice/external/libs/boost/.*\)$|\1|p' |
  sort -u >"$work/boost-headers.txt"

echo "Copying the engine into ios/ThirdParty/RHVoice-spm"
dest="$root/ios/ThirdParty/RHVoice-spm"
rm -rf "$dest"
mkdir -p "$dest/RHVoice/RHVoice"
cp "$work/spm/Package.swift" "$work/spm/LICENSE" "$work/spm/README.md" "$dest/"
cp -R "$work/spm/Sources" "$dest/Sources"
cp -R "$work/spm/RHVoice/include" "$dest/RHVoice/include"
# Everything Package.swift names as a source, an exclude or a version file.
for path in LICENSE.md README.md licenses \
  src/core src/hts_engine src/lib src/audio src/include \
  src/third-party/utf8 src/third-party/rapidxml \
  src/wininst/SConscript src/pkg/SConscript; do
  mkdir -p "$dest/RHVoice/RHVoice/$(dirname "$path")"
  cp -R "$rhvoice/$path" "$dest/RHVoice/RHVoice/$path"
done
while read -r header; do
  mkdir -p "$dest/$(dirname "$header")"
  cp "$work/spm/$header" "$dest/$header"
done <"$work/boost-headers.txt"
# Boost.Config and Boost.Predef pick headers by compiler and platform, so a
# newer Xcode may want one the build above did not: they are kept whole.
for lib in config predef; do
  rm -rf "$dest/RHVoice/RHVoice/external/libs/boost/libs/$lib/include"
  mkdir -p "$dest/RHVoice/RHVoice/external/libs/boost/libs/$lib"
  cp -R "$rhvoice/external/libs/boost/libs/$lib/include" \
    "$dest/RHVoice/RHVoice/external/libs/boost/libs/$lib/include"
done
cp "$rhvoice/external/libs/boost/libs/json/LICENSE_1_0.txt" \
  "$dest/RHVoice/RHVoice/external/libs/boost/LICENSE_1_0.txt"

echo "Building the trimmed copy, adding any header it still misses"
# Boost's include directories in the order Package.swift searches them.
search=$(grep -o '"external/libs/boost/libs/[^"]*"' "$work/spm/Package.swift" | tr -d '"')
for round in $(seq 1 30); do
  rm -rf "$work/check" "$work/check-derived"
  cp -R "$dest" "$work/check"
  : >"$work/check.log"
  for destination in 'generic/platform=iOS' 'generic/platform=iOS Simulator'; do
    (cd "$work/check" && xcodebuild -quiet -scheme RHVoiceObjC \
      -destination "$destination" -configuration Release \
      -derivedDataPath "$work/check-derived" build >>"$work/check.log" 2>&1) || true
  done
  missing=$(sed -n "s|^.*/check/\(.*\):[0-9]*:[0-9]*: fatal error: '\(.*\)' file not found|\1 \2|p" "$work/check.log" | sort -u)
  if [ -z "$missing" ]; then
    if grep -q "error:" "$work/check.log"; then
      grep -m 10 "error:" "$work/check.log" >&2
      exit 1
    fi
    break
  fi
  echo "  round $round: $(echo "$missing" | wc -l | tr -d ' ') missing"
  while read -r from header; do
    found=""
    for dir in "$(dirname "$from")" $(for d in $search; do echo "RHVoice/RHVoice/$d"; done); do
      if [ -f "$work/spm/$dir/$header" ]; then found="$dir/$header"; break; fi
    done
    if [ -z "$found" ]; then
      echo "Cannot find $header (included from $from)" >&2
      exit 1
    fi
    mkdir -p "$dest/$(dirname "$found")"
    cp "$work/spm/$found" "$dest/$found"
    echo "$found" >>"$work/boost-headers.txt"
  done <<<"$missing"
done
sort -u -o "$work/boost-headers.txt" "$work/boost-headers.txt"

boost_count=$(wc -l <"$work/boost-headers.txt" | tr -d ' ')
cat >"$dest/VENDORED.txt" <<EOF
RHVoice for iOS, vendored by tool/vendor_rhvoice.sh -- rerun it to update.

RHVoice-spm $SPM_TAG ($SPM_URL)
  commit $SPM_COMMIT
  Package.swift, Sources/, LICENSE, README.md: unchanged.
RHVoice ($(git -C "$rhvoice" describe --tags --always 2>/dev/null || echo "$RHVOICE_COMMIT"))
  commit $RHVOICE_COMMIT (https://github.com/RHVoice/RHVoice)
  LICENSE.md, README.md, licenses/, src/{core,hts_engine,lib,audio,include},
  src/third-party/{utf8,rapidxml}, src/wininst/SConscript, src/pkg/SConscript:
  unchanged.
  external/libs/boost: the $boost_count Boost headers the build includes, and
  all of Boost.Config and Boost.Predef, unchanged, at the commits RHVoice pins.
  Boost is under the Boost Software License 1.0 (LICENSE_1_0.txt).

Left out: RHVoice's other submodules (voices, languages, CLDR), which the
build does not use. Licences: RHVoice-spm GPL-2.0 (LICENSE); RHVoice GPL-2.0
(LICENSE.md), its core LGPL-2.1-or-later and hts_engine GPL-2.0-or-later as
their file headers say.
EOF

echo "Copying the voice data into ios/Runner/RHVoiceData"
data="$root/ios/Runner/RHVoiceData"
rm -rf "$data"
mkdir -p "$data/languages/Macedonian" "$data/voices/suze"
(cd "$rhvoice/data/languages/Macedonian" && tar --exclude .git -cf - .) |
  (cd "$data/languages/Macedonian" && tar -xf -)
git clone --quiet "$SUZE_URL" "$work/suze"
git -C "$work/suze" checkout --quiet "$SUZE_COMMIT"
cp "$work/suze/README.md" "$work/suze/voice.info" "$work/suze/voice.params" \
  "$data/voices/suze/"
cp -R "$work/suze/$SUZE_RATE" "$data/voices/suze/$SUZE_RATE"

cat >"$data/SOURCES.txt" <<EOF
Voice data read by the RHVoice engine, bundled by tool/vendor_rhvoice.sh.
Every file is copied from upstream unchanged.

languages/Macedonian
  https://github.com/RHVoice/Macedonian, commit $MACEDONIAN_COMMIT
  (the commit RHVoice $RHVOICE_COMMIT pins). Licence: COPYING (AGPL-3.0).

voices/suze
  $SUZE_URL, commit $SUZE_COMMIT.
  README.md, voice.info, voice.params and the $SUZE_RATE folder; the other
  sample rate is not shipped.
  Suze - Macedonian female voice for RHVoice. Copyright UNICEF. Licensed under
  Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 International
  (https://creativecommons.org/licenses/by-nc-nd/4.0/). See README.md.

SHA-256:
$(cd "$data" && find languages voices -type f | LC_ALL=C sort | xargs shasum -a 256)
EOF

echo "Done: $(du -sh "$dest" | cut -f1) of engine source, $(du -sh "$data" | cut -f1) of voice data."
