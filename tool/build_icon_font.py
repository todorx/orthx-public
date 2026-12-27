#!/usr/bin/env python3
"""Builds assets/fonts/KandiloIcons.ttf from the drawings in tool/icons/*.svg.

A font holds only filled shapes, so every stroke is turned into its outline
first. The order of ICONS fixes each glyph's code point, which
lib/theme/app_icons.dart names: add new icons at the end.

    pip install fonttools skia-pathops
    python3 tool/build_icon_font.py
"""

import pathlib
import xml.etree.ElementTree as ET

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import SVGPath

ICONS = [
    "today", "calendar", "bible", "prayers", "discover",
    "fast_none", "fast_dairy", "fast_fish", "fast_oil", "fast_strict",
    "bell", "kandilo", "saint", "holy_place", "monastery", "church",
    "troparion", "kontakion", "life",
]
FIRST_CODE_POINT = 0xE000
# 24 drawing units fill the em, as in the Material icons.
EM = 960
SCALE = EM / 24

ROOT = pathlib.Path(__file__).resolve().parent.parent


def outline(svg_file):
    """The filled outline of one drawing, in its own 24 x 24 units."""
    root = ET.parse(svg_file).getroot()
    shapes = []
    for element in root:
        attrs = {**root.attrib, **element.attrib}
        source = ET.Element(root.tag)
        source.append(element)
        path = pathops.Path()
        SVGPath.fromstring(ET.tostring(source)).draw(path.getPen())
        if attrs.get("fill", "none") != "none":
            shapes.append(pathops.Path(path))
        if attrs.get("stroke", "none") != "none":
            path.stroke(
                float(attrs["stroke-width"]),
                pathops.LineCap.ROUND_CAP,
                pathops.LineJoin.ROUND_JOIN,
                4,
            )
            path.convertConicsToQuads()
            shapes.append(path)
    result = pathops.Path()
    for shape in shapes:
        result = pathops.op(result, shape, pathops.PathOp.UNION)
    return result


def main():
    names = [".notdef", *ICONS]
    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    for name in ICONS:
        pen = TTGlyphPen(None)
        # SVG has y running down, a font has it running up.
        flipped = TransformPen(
            Cu2QuPen(pen, max_err=1, reverse_direction=True),
            (SCALE, 0, 0, -SCALE, 0, EM),
        )
        outline(ROOT / "tool" / "icons" / f"{name}.svg").draw(flipped)
        glyphs[name] = pen.glyph()

    font = FontBuilder(EM, isTTF=True)
    font.setupGlyphOrder(names)
    font.setupCharacterMap(
        {FIRST_CODE_POINT + i: name for i, name in enumerate(ICONS)}
    )
    font.setupGlyf(glyphs)
    glyf = font.font["glyf"]
    for name in names:
        glyf[name].recalcBounds(glyf)
    font.setupHorizontalMetrics(
        {name: (EM, getattr(glyf[name], "xMin", 0)) for name in names}
    )
    font.setupHorizontalHeader(ascent=EM, descent=0)
    font.setupNameTable({"familyName": "KandiloIcons", "styleName": "Regular"})
    font.setupOS2(
        sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0,
        usWinAscent=EM, usWinDescent=0,
    )
    font.setupPost()
    # A fixed date, so the same drawings give the same bytes.
    font.font["head"].created = font.font["head"].modified = 3_800_000_000
    font.font.recalcTimestamp = False
    font.save(ROOT / "assets" / "fonts" / "KandiloIcons.ttf")


if __name__ == "__main__":
    main()
