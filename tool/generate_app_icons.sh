#!/bin/bash
# Renders every launcher icon and the iOS launch image from the app's logo,
# assets/app-icons/logo.png: a golden censer (кандило / кадилница) on deep
# burgundy (#33010C). The drawing is tool/icons/app_icon.svg.
# Export a square PNG of at least 1024 px, put it at that
# path, and run this script again.
#
# macOS only: sips + python3 stdlib do the work. The logo's ground is BG below;
# keep it the same as the logo's background, the launch screen's background
# (ios/Runner/Base.lproj/LaunchScreen.storyboard) and ic_launcher_background
# (android/app/src/main/res/values/ic_launcher_background.xml).
#
#  - iOS: AppIcon.appiconset in every size.
#  - iOS launch screen: LaunchLogo.imageset, the logo at 200 pt (1x-3x), on a
#    screen of the same burgundy, with its top hanging stem feathered gently
#    into the background so the centered square's top edge does not show.
#  - Android: ic_launcher.png (the logo) in the five densities, and the
#    adaptive icon's foreground: the logo padded by 21% a side in its own
#    burgundy so the censer sits inside the 66/108 safe zone any launcher mask
#    keeps, while extending the top hanging stem seamlessly to the top edge.
#
# App Store Connect rejects an icon with an alpha channel; a logo that has
# one goes through a JPEG at full quality to drop it.
set -euo pipefail

cd "$(dirname "$0")/.."

SRC="assets/app-icons/logo.png"
BG="33010C"   # rgb(51, 1, 12)
IOS_ICONS="ios/Runner/Assets.xcassets/AppIcon.appiconset"
IOS_LAUNCH="ios/Runner/Assets.xcassets/LaunchLogo.imageset"
ANDROID_RES="android/app/src/main/res"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

[ -f "$SRC" ] || { echo "missing $SRC" >&2; exit 1; }
side="$(sips -g pixelWidth "$SRC" | tail -1 | awk '{print $2}')"
[ "$side" = "$(sips -g pixelHeight "$SRC" | tail -1 | awk '{print $2}')" ] \
  || { echo "$SRC is not square" >&2; exit 1; }
[ "$side" -ge 1024 ] || { echo "$SRC is ${side}px; it needs 1024 or more" >&2; exit 1; }

# The logo, opaque.
if [ "$(sips -g hasAlpha "$SRC" | tail -1 | awk '{print $2}')" = "yes" ]; then
  sips -s format jpeg -s formatOptions 100 "$SRC" --out "$WORK/flat.jpg" >/dev/null
  sips -s format png "$WORK/flat.jpg" --out "$WORK/logo.png" >/dev/null
else
  cp "$SRC" "$WORK/logo.png"
fi

# resize <from.png> <pixels> <out.png>
resize() { sips -s format png -z "$2" "$2" "$1" --out "$3" >/dev/null; }

resize "$WORK/logo.png" 1024 "$WORK/logo1024.png"
# Small sizes come from a 512 px step, so the fine chain and cross work survives.
resize "$WORK/logo1024.png" 512 "$WORK/logo512.png"

# Build two derived master canvases via BMP + stdlib Python (zero external deps):
#   1. padded.bmp: 142% canvas (padded with BG, edges blended smoothly, top
#      hanging stem extended cleanly up to y=0) for Android adaptive foreground.
#   2. launch.bmp: 1024x1024 with a soft fade into BG at the outer border so
#      the centered LaunchLogo blends invisibly into LaunchScreen.storyboard.
sips -s format bmp "$WORK/logo1024.png" --out "$WORK/logo1024.bmp" >/dev/null
python3 - "$WORK/logo1024.bmp" "$WORK/padded.bmp" "$WORK/launch.bmp" "$BG" <<'PY'
import struct, sys

src_path, pad_path, launch_path, bg_hex = sys.argv[1:5]
bg_r, bg_g, bg_b = int(bg_hex[0:2], 16), int(bg_hex[2:4], 16), int(bg_hex[4:6], 16)

with open(src_path, "rb") as f:
    raw = f.read()

off = struct.unpack_from("<I", raw, 10)[0]
w, h = struct.unpack_from("<ii", raw, 18)
bpp = struct.unpack_from("<H", raw, 28)[0]
top_down = h < 0
h = abs(h)
stride = ((w * bpp + 31) // 32) * 4
bypp = bpp // 8

# Read source as top-down RGB bytearray
src = bytearray(w * h * 3)
for y in range(h):
    srow = y if top_down else (h - 1 - y)
    base = off + srow * stride
    drow = y * w * 3
    for x in range(w):
        i = base + x * bypp
        j = drow + x * 3
        src[j] = raw[i + 2]
        src[j + 1] = raw[i + 1]
        src[j + 2] = raw[i]

def write_bmp(path, bw, bh, rgb):
    bstride = ((bw * 3 + 3) // 4) * 4
    pad = b"\x00" * (bstride - bw * 3)
    img_size = bstride * bh
    file_size = 54 + img_size
    hdr = struct.pack(
        "<2sIHHI IIIHHIIIIII",
        b"BM", file_size, 0, 0, 54,
        40, bw, bh, 1, 24, 0, img_size, 2835, 2835, 0, 0,
    )
    out = bytearray(hdr)
    for y in range(bh - 1, -1, -1):
        row = y * bw * 3
        for x in range(bw):
            j = row + x * 3
            out.append(rgb[j + 2])
            out.append(rgb[j + 1])
            out.append(rgb[j])
        out.extend(pad)
    with open(path, "wb") as f:
        f.write(out)

# 1. Android adaptive foreground: 142% canvas (1454x1454) with logo placed at
#    y_off = 225, x_off = 215 so the censer (y=0..906) sits cleanly inside the
#    66/108 circular safe zone, and extend row y=12..20 of the hanging stem up
#    to y=0 so the chain never cuts off mid-air on any launcher mask.
pw = int(w * 142 / 100)
ph = pw
x_off = (pw - w) // 2
y_off = (ph - h) // 2
padded = bytearray([bg_r, bg_g, bg_b] * (pw * ph))

# Blend outer 24px of left/right/bottom edges smoothly into exact BG color
# so there is never a visible seam between the source vignette and BG.
edge_fade = 28
for y in range(h):
    dy = y + y_off
    for x in range(w):
        dx = x + x_off
        si = (y * w + x) * 3
        r, g, b = src[si], src[si + 1], src[si + 2]
        # Only fade near left, right, bottom (NOT top, where the stem is!)
        fx = min(x, w - 1 - x) / edge_fade
        fy = (h - 1 - y) / edge_fade
        t = min(1.0, fx, fy)
        if t < 1.0:
            r = int(round(bg_r + (r - bg_r) * t))
            g = int(round(bg_g + (g - bg_g) * t))
            b = int(round(bg_b + (b - bg_b) * t))
        di = (dy * pw + dx) * 3
        padded[di] = r
        padded[di + 1] = g
        padded[di + 2] = b

# Extend the vertical hanging stem seamlessly from y_off upward to y = 0,
# sampling a clean horizontal slice (row 20 of source, where the vertical rod is uniform).
stem_row = 20
for y in range(y_off):
    for x in range(w):
        si = (stem_row * w + x) * 3
        r, g, b = src[si], src[si + 1], src[si + 2]
        # Fade sides into BG just like the body so background matches seamlessly
        fx = min(x, w - 1 - x) / edge_fade
        t = min(1.0, fx)
        # Only keep stem pixels (above background brightness); background becomes exact BG
        if abs(r - bg_r) + abs(g - bg_g) + abs(b - bg_b) <= 22:
            r, g, b = bg_r, bg_g, bg_b
        elif t < 1.0:
            r = int(round(bg_r + (r - bg_r) * t))
            g = int(round(bg_g + (g - bg_g) * t))
            b = int(round(bg_b + (b - bg_b) * t))
        di = (y * pw + (x + x_off)) * 3
        padded[di] = r
        padded[di + 1] = g
        padded[di + 2] = b

write_bmp(pad_path, pw, ph, padded)

# 2. Launch logo: fade outer 48px on all 4 sides (and top 96px of stem) smoothly
#    into exact BG so the centered 200pt LaunchLogo has no visible square edge.
launch = bytearray(w * h * 3)
for y in range(h):
    for x in range(w):
        si = (y * w + x) * 3
        r, g, b = src[si], src[si + 1], src[si + 2]
        fx = min(x, w - 1 - x) / 48.0
        fb = (h - 1 - y) / 48.0
        ft = y / 96.0
        t = min(1.0, fx, fb, ft)
        t = t * t * (3.0 - 2.0 * t)  # smoothstep
        launch[si] = int(round(bg_r + (r - bg_r) * t))
        launch[si + 1] = int(round(bg_g + (g - bg_g) * t))
        launch[si + 2] = int(round(bg_b + (b - bg_b) * t))

write_bmp(launch_path, w, h, launch)
PY

sips -s format png "$WORK/padded.bmp" --out "$WORK/padded.png" >/dev/null
sips -s format png "$WORK/launch.bmp" --out "$WORK/launch1024.png" >/dev/null
resize "$WORK/padded.png" 432 "$WORK/padded432.png"

# iOS icons.
for spec in \
  20:Icon-App-20x20@1x.png 40:Icon-App-20x20@2x.png 60:Icon-App-20x20@3x.png \
  29:Icon-App-29x29@1x.png 58:Icon-App-29x29@2x.png 87:Icon-App-29x29@3x.png \
  40:Icon-App-40x40@1x.png 80:Icon-App-40x40@2x.png 120:Icon-App-40x40@3x.png \
  120:Icon-App-60x60@2x.png 180:Icon-App-60x60@3x.png \
  76:Icon-App-76x76@1x.png 152:Icon-App-76x76@2x.png \
  167:Icon-App-83.5x83.5@2x.png 1024:Icon-App-1024x1024@1x.png; do
  px="${spec%%:*}"; name="${spec#*:}"
  if [ "$px" -eq 1024 ]; then cp "$WORK/logo1024.png" "$IOS_ICONS/$name"
  elif [ "$px" -le 180 ]; then resize "$WORK/logo512.png" "$px" "$IOS_ICONS/$name"
  else resize "$WORK/logo1024.png" "$px" "$IOS_ICONS/$name"; fi
done

# iOS launch image, 200 pt.
resize "$WORK/launch1024.png" 200 "$IOS_LAUNCH/LaunchLogo.png"
resize "$WORK/launch1024.png" 400 "$IOS_LAUNCH/LaunchLogo@2x.png"
resize "$WORK/launch1024.png" 600 "$IOS_LAUNCH/LaunchLogo@3x.png"

# Android.
for spec in mdpi:48:108 hdpi:72:162 xhdpi:96:216 xxhdpi:144:324 xxxhdpi:192:432; do
  IFS=: read -r density icon fg <<<"$spec"
  resize "$WORK/logo512.png" "$icon" "$ANDROID_RES/mipmap-$density/ic_launcher.png"
  if [ "$fg" -eq 432 ]; then
    cp "$WORK/padded432.png" "$ANDROID_RES/mipmap-$density/ic_launcher_foreground.png"
  else
    resize "$WORK/padded432.png" "$fg" "$ANDROID_RES/mipmap-$density/ic_launcher_foreground.png"
  fi
done

fail=0
for f in "$IOS_ICONS"/*.png "$IOS_LAUNCH"/*.png "$ANDROID_RES"/mipmap-*/ic_launcher*.png; do
  if [ "$(sips -g hasAlpha "$f" | tail -1 | awk '{print $2}')" != "no" ]; then
    echo "alpha channel in $f -- App Store Connect rejects this" >&2
    fail=1
  fi
done
[ "$fail" -eq 0 ] || exit 1
echo "Rendered the iOS icons, the launch image and the Android icons from $SRC, all opaque."
