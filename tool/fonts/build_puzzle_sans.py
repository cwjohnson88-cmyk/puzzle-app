#!/usr/bin/env python3
"""Derives the bundled PuzzleSans family from Montserrat (SIL OFL 1.1).

This is a DESIGN-TIME tool. It is not part of the build, CI does not run it,
and the app never depends on Python. It exists so the three .ttf files in
`assets/fonts/` are reproducible rather than mystery binaries — run it again
and you get the same bytes-worth of geometry.

    python tool/fonts/build_puzzle_sans.py <path-to-montserrat-dir>

Requires `fonttools` (design-time only; NOT a pub dependency and not shipped).

WHY A DERIVED FONT AT ALL
-------------------------
VISUAL_BAR §4.40 requires the family behind `Type.family` to be a geometric
grotesque with tabular figures and five specific letterforms:

    (a) a `7` with no crossbar
    (b) a `1` with an angled flag and no foot serif
    (c) a CLOSED `4`
    (d) large, near-circular bowls on `6`/`8`/`9`
    (e) a capital `I` with full top and bottom crossbars

Montserrat is the right skeleton — it is the most circular-bowled geometric
grotesque available under a licence we can actually ship (measured: its `0`
is 0.87 wide-over-tall and its `8` 0.80, against Roboto's 0.66), and it clears
(a) and (b) as drawn. It fails (c) and (e), and this vintage of it has neither
a `tnum` feature nor uniform digit advances, so it fails "tabular figures" too.

Three mechanical derivations fix exactly those three things and touch nothing
else. Every edit below is straight-line polygon work on glyphs that are already
straight-line polygons — no curve refitting, no interpolation, no autohinting.

    1. CLOSE THE `4` (§4.40c). Montserrat draws a short stem that stops at
       roughly 62% of cap height, which leaves the counter open to the right.
       The stem is extended to the cap line and the now-enclosed triangle is
       added as a second, opposite-wound contour. Every existing edge angle and
       stroke width is preserved — the diagonal, the crossbar and the stem
       widths are untouched — so the glyph still reads as the same design.

    2. CROSSBAR THE CAPITAL `I` (§4.40e). Montserrat's `I` is a bare rectangle,
       indistinguishable from a lowercase `l` or a grid line. §4.40 wants the
       crossbars specifically so that a lone `I` in a white Word Search or
       Cryptogram cell does not read as a text cursor. The bars are drawn at
       the font's own horizontal stroke weight, taken from the `T` crossbar of
       the same weight, so they are not a guess.

    3. TABULAR FIGURES (§4.1.10, §5.4). The ten digits are re-spaced onto one
       common advance and re-centred inside it. Done to the DEFAULT figures
       rather than as a `tnum` alternate set on purpose: this app has no running
       text where proportional digits would be preferable — every digit it draws
       is a level number, a clue, a counter or a clock — and doing it in the
       defaults means a module that forgets `Type.tabular` still cannot jitter.

LICENCE
-------
Montserrat is (c) 2011-2012 Julieta Ulanovsky, SIL Open Font License 1.1, with
'Montserrat' as a Reserved Font Name. The OFL permits modification and
redistribution; it REQUIRES that a modified version not carry the reserved
name, which is why the output is called PuzzleSans, and that the licence travel
with the font, which is why `assets/fonts/OFL.txt` is shipped alongside.
"""

import sys
import os

from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.recordingPen import DecomposingRecordingPen, RecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen

FAMILY = "PuzzleSans"

WEIGHTS = [
    # (source file, style name, OS/2 weight class)
    ("Montserrat-Regular.ttf", "Regular", 400),
    ("Montserrat-Bold.ttf", "Bold", 700),
    ("Montserrat-Black.ttf", "Black", 900),
]

DIGITS = ["zero", "one", "two", "three", "four", "five",
          "six", "seven", "eight", "nine"]

# Sidebearing designed into the tabular advance, in ems. The level grid sets a
# digit at roughly a quarter of the cell, where this lands near 1.5 logical px
# of air either side — enough that "88" does not read as one blob, tight enough
# that the numeral still clears §4.34's 50-60%-of-the-cell band.
TABULAR_SIDEBEARING_EM = 0.028

# Crossbar width on the capital `I`, as a multiple of its own stem width. Wide
# enough that the bars are unmistakable at a board cell's size, narrow enough
# that the glyph still reads as geometric rather than as a slab serif.
I_BAR_OF_STEM = 2.2


def signed_area(points):
    """Shoelace. Negative is clockwise in font coordinates (y up)."""
    total = 0.0
    for i, (x0, y0) in enumerate(points):
        x1, y1 = points[(i + 1) % len(points)]
        total += x0 * y1 - x1 * y0
    return total / 2.0


def wind(points, clockwise):
    """Returns `points` wound the requested way."""
    is_clockwise = signed_area(points) < 0
    return list(points) if is_clockwise == clockwise else list(reversed(points))


def record(font, name):
    """Snapshots a glyph's outline, decomposing any components it is built from.

    `9` is a composite of a rotated `6`, so the digits cannot be rewritten in
    place one at a time — moving `6` would drag `9` with it, and decomposing
    `9` afterwards would bake in the move twice. Every outline is captured up
    front and only then written back.
    """
    pen = DecomposingRecordingPen(font.getGlyphSet())
    font.getGlyphSet()[name].draw(pen)
    return pen.value


def write_recording(font, name, value, dx, advance):
    """Replays a snapshot `dx` to the right, and sets the advance."""
    pen = TTGlyphPen(None)
    transform = TransformPen(pen, (1, 0, 0, 1, dx, 0))
    for op, args in value:
        getattr(transform, op)(*args)
    glyph = pen.glyph()
    glyph.recalcBounds(font["glyf"])
    font["glyf"][name] = glyph
    font["hmtx"][name] = (int(round(advance)), int(glyph.xMin))


def polygon_contours(font, name):
    """Every contour of a straight-line glyph, as lists of integer points."""
    pen = RecordingPen()
    font.getGlyphSet()[name].draw(pen)
    contours, current = [], []
    for op, args in pen.value:
        if op == "moveTo":
            current = [tuple(round(c) for c in args[0])]
        elif op == "lineTo":
            current.append(tuple(round(c) for c in args[0]))
        elif op in ("closePath", "endPath"):
            if current:
                contours.append(current)
            current = []
        else:
            raise ValueError(f"{name} is not a straight-line glyph ({op})")
    return contours


def set_glyph(font, name, contours, advance):
    """Writes `contours` into `name` and sets its advance and left sidebearing."""
    pen = TTGlyphPen(None)
    for contour in contours:
        pen.moveTo(contour[0])
        for point in contour[1:]:
            pen.lineTo(point)
        pen.closePath()
    glyph = pen.glyph()
    glyph.recalcBounds(font["glyf"])
    font["glyf"][name] = glyph
    left = min(x for contour in contours for x, _ in contour)
    font["hmtx"][name] = (int(round(advance)), int(round(left)))


# --------------------------------------------------------------------------
# 1. the closed `4`
# --------------------------------------------------------------------------

def close_four(font):
    """Extends the `4`'s stem to the cap line so its counter encloses.

    Montserrat's `4` is one 15-point polygon. Read in order it is: the stem's
    left edge, the stem's short top, the stem's right edge, the crossbar's
    right arm, the stem's foot, the crossbar's underside, then the diagonal up
    to the apex and back down. The counter fails to close only because the stem
    top stops well below the cap line, leaving the triangle open to the right.

    The fix reuses the glyph's own geometry rather than inventing any: the stem
    keeps its exact width and both its edges, the diagonal keeps its exact
    angle, and the stem simply grows upward until its right edge reaches the
    cap line. The triangle that this encloses — bounded by the crossbar's top,
    the stem's left edge and the diagonal's right edge — becomes a second
    contour wound the other way, which is what cuts it out.
    """
    contours = polygon_contours(font, "four")
    assert len(contours) == 1, "expected Montserrat's single-contour `4`"
    p = contours[0]

    # Name the points the outline already gives us. The polygon always starts
    # at the foot of the stem's left edge and runs anticlockwise from there.
    stem_left = p[0][0]              # x of the stem's left edge
    crossbar_top = p[0][1]           # y of the crossbar's top
    stem_right = p[2][0]             # x of the stem's right edge
    bar_right_top = p[4]             # crossbar right arm, top corner
    bar_right_bottom = p[5]
    bar_inner_bottom = p[6]
    stem_foot_right = p[7]
    stem_foot_left = p[8]
    bar_left_inner = p[9]
    bar_left_bottom = p[10]
    bar_left_top = p[11]
    apex_left = p[12]                # diagonal's left edge, at the cap line
    apex_right = p[13]               # diagonal's right edge, at the cap line
    diagonal_foot = p[14]            # diagonal's right edge, at the crossbar
    cap = apex_left[1]

    # Where the stem's left edge crosses the diagonal's right edge. That point
    # is the apex of the counter, and it is derived, not chosen.
    dx = apex_right[0] - diagonal_foot[0]
    dy = apex_right[1] - diagonal_foot[1]
    counter_apex_y = diagonal_foot[1] + (stem_left - diagonal_foot[0]) * dy / dx

    # The outline, with the stem carried up to the cap line. The top edge now
    # runs from the diagonal's left edge across to the stem's right edge.
    outer = [
        (apex_left[0], cap),
        (stem_right, cap),
        (stem_right, crossbar_top),
        bar_right_top,
        bar_right_bottom,
        bar_inner_bottom,
        stem_foot_right,
        stem_foot_left,
        bar_left_inner,
        bar_left_bottom,
        bar_left_top,
    ]

    counter = [
        (diagonal_foot[0], crossbar_top),
        (stem_left, crossbar_top),
        (stem_left, round(counter_apex_y)),
    ]

    advance = font["hmtx"]["four"][0]
    set_glyph(font, "four",
              [wind(outer, clockwise=True), wind(counter, clockwise=False)],
              advance)


# --------------------------------------------------------------------------
# 2. the crossbarred capital `I`
# --------------------------------------------------------------------------

def crossbar_i(font):
    """Adds full top and bottom crossbars to the capital `I`.

    The bar thickness is lifted from the same weight's own `T`, whose crossbar
    is the font's horizontal stroke weight by definition, so the bars sit at
    the correct optical weight for the weight being built instead of at a
    guessed fraction of the stem.
    """
    stem = polygon_contours(font, "I")
    assert len(stem) == 1 and len(stem[0]) == 4, "expected a rectangular `I`"
    xs = [x for x, _ in stem[0]]
    ys = [y for _, y in stem[0]]
    stem_width = max(xs) - min(xs)
    cap = max(ys)

    # `T`'s crossbar: its top is the cap line and its underside is the lowest
    # y on the glyph above the stem's shoulder. Taking the glyph's own bounds
    # and the first point's y gives the arm thickness directly.
    t_contour = polygon_contours(font, "T")[0]
    bar_thickness = cap - min(y for _, y in t_contour if y > 0)

    bar_width = round(stem_width * I_BAR_OF_STEM)
    sidebearing = font["hmtx"]["I"][1]

    left = sidebearing
    right = left + bar_width
    centre = (left + right) / 2.0
    stem_left = round(centre - stem_width / 2.0)
    stem_right = stem_left + stem_width
    top_bar = cap - bar_thickness

    outline = [
        (left, 0),
        (left, bar_thickness),
        (stem_left, bar_thickness),
        (stem_left, top_bar),
        (left, top_bar),
        (left, cap),
        (right, cap),
        (right, top_bar),
        (stem_right, top_bar),
        (stem_right, bar_thickness),
        (right, bar_thickness),
        (right, 0),
    ]

    set_glyph(font, "I", [wind(outline, clockwise=True)],
              right + sidebearing)


# --------------------------------------------------------------------------
# 3. tabular figures
# --------------------------------------------------------------------------

def tabularise_digits(font):
    """Re-spaces the ten digits onto one advance, each centred within it.

    Run AFTER `close_four`, so the `4` is measured in its final shape.
    """
    upm = font["head"].unitsPerEm

    outlines, bounds = {}, {}
    for name in DIGITS:
        outlines[name] = record(font, name)
        pen = BoundsPen(None)
        for op, args in outlines[name]:
            getattr(pen, op)(*args)
        bounds[name] = pen.bounds

    widest = max(b[2] - b[0] for b in bounds.values())
    advance = int(round(widest + 2 * TABULAR_SIDEBEARING_EM * upm))

    for name in DIGITS:
        x_min, _, x_max, _ = bounds[name]
        ink = x_max - x_min
        shift = round((advance - ink) / 2.0 - x_min)
        write_recording(font, name, outlines[name], shift, advance)

    return advance


# --------------------------------------------------------------------------
# naming — the OFL forbids reusing the reserved name on a modified font
# --------------------------------------------------------------------------

def rename(font, style):
    name = font["name"]
    full = FAMILY if style == "Regular" else f"{FAMILY} {style}"
    # Black is not one of the four styles the legacy ID1/ID2 pair can express,
    # so it takes the usual workaround: a standalone legacy family, with the
    # typographic family and subfamily in ID16/ID17 carrying the real grouping.
    legacy_family = FAMILY if style in ("Regular", "Bold") else full
    legacy_style = style if style in ("Regular", "Bold") else "Regular"

    notice = (
        "Copyright (c) 2011-2012 Julieta Ulanovsky, with Reserved Font Name "
        "'Montserrat'. Licensed under the SIL Open Font License, Version 1.1. "
        "PuzzleSans is a modified version: the `4` is closed, the capital `I` "
        "is given top and bottom crossbars, and the figures are re-spaced to a "
        "single tabular advance. It is not Montserrat and is not endorsed by "
        "the original author."
    )

    for record in list(name.names):
        if record.nameID in (1, 2, 3, 4, 6, 16, 17):
            name.removeNames(record.nameID, record.platformID,
                             record.platEncID, record.langID)

    def put(name_id, value):
        name.setName(value, name_id, 3, 1, 0x409)   # Windows / Unicode / en-US
        name.setName(value, name_id, 1, 0, 0)       # Mac / Roman / English

    put(0, notice)
    put(1, legacy_family)
    put(2, legacy_style)
    put(3, f"{FAMILY}-{style}; derived from Montserrat")
    put(4, full)
    put(6, f"{FAMILY}-{style}")
    put(16, FAMILY)
    put(17, style)
    put(13, "This Font Software is licensed under the SIL Open Font License, "
            "Version 1.1. See assets/fonts/OFL.txt.")
    put(14, "https://scripts.sil.org/OFL")


def build(source_dir, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for filename, style, weight_class in WEIGHTS:
        font = TTFont(os.path.join(source_dir, filename))

        close_four(font)
        crossbar_i(font)
        advance = tabularise_digits(font)
        rename(font, style)

        font["OS/2"].usWeightClass = weight_class
        out = os.path.join(out_dir, f"{FAMILY}-{style}.ttf")
        font.save(out)

        upm = font["head"].unitsPerEm
        print(f"{FAMILY}-{style}.ttf  tabular advance {advance} "
              f"({advance / upm:.4f} em)  {os.path.getsize(out):,} bytes")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    here = os.path.dirname(os.path.abspath(__file__))
    build(sys.argv[1], os.path.join(here, "..", "..", "assets", "fonts"))
