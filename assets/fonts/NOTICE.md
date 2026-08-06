# PuzzleSans — the bundled type family

`PuzzleSans-Regular.ttf`, `PuzzleSans-Bold.ttf` and `PuzzleSans-Black.ttf` are a
**modified version of Montserrat**.

> Montserrat is Copyright (c) 2011–2012 Julieta Ulanovsky
> (julieta.ulanovsky@gmail.com), with Reserved Font Name 'Montserrat'.
> Licensed under the SIL Open Font License, Version 1.1 — see `OFL.txt`.

The OFL permits modification and redistribution. It **requires** that a modified
version not carry the Reserved Font Name, which is why these files are called
PuzzleSans and not Montserrat, and that the licence travel with the font, which
is why `OFL.txt` sits beside them. PuzzleSans is not Montserrat and is not
endorsed by its author.

## Why the family is bundled at all

`Type.family` was `null`, so every glyph in the app was the platform default —
Roboto on Android, Segoe on Windows, San Francisco on iOS. Beyond looking like
whatever the OS happened to supply, that also meant the app rendered
differently on every platform and had no tabular figures anywhere.

Montserrat is the skeleton because it is the most circular-bowled geometric
grotesque available under a licence this app can ship. Measured width-over-height
of the bowls, which is what VISUAL_BAR §4.40(d) asks about:

| | `0` | `6` | `8` | `9` |
|---|---|---|---|---|
| PuzzleSans Bold | 0.872 | 0.788 | 0.802 | 0.788 |
| Roboto Bold (the old default) | 0.658 | 0.673 | 0.658 | 0.659 |

## What was changed, and why

Montserrat as drawn fails three of VISUAL_BAR §4.40's requirements. Three
mechanical derivations fix exactly those and touch nothing else — no restyling,
no re-spacing of anything but the figures, no curve refitting. The recipe is
`tool/fonts/build_puzzle_sans.py`, which is design-time only: it is not part of
the build, CI never runs it, and `fonttools` is **not** a dependency of this app.

1. **The `4` is closed** (§4.40c). Montserrat's stem stops at about 62% of cap
   height, leaving the counter open to the right. The stem is carried up to the
   cap line and the triangle that this encloses is cut out as a second contour.
   Every existing edge angle and stroke width is preserved.

2. **The capital `I` gets top and bottom crossbars** (§4.40e). Montserrat's `I`
   is a bare rectangle, indistinguishable from a lowercase `l`. §4.40 wants the
   crossbars specifically so a lone `I` in a Word Search or Cryptogram cell does
   not read as a text cursor or a grid line. Bar thickness is taken from the same
   weight's own `T` crossbar, so it is the font's real horizontal stroke weight
   rather than a guessed fraction. The bars are 2.2× the stem, which puts the
   `I`'s ink at 2.27× the `l`'s.

3. **The figures are tabular** (§4.1.10, §5.4). This vintage of Montserrat has
   neither a `tnum` feature nor uniform digit advances — its `1` is 0.41 em
   against its `0` at 0.69 em, so any counter or clock would visibly jitter. The
   ten digits are re-spaced onto one advance and re-centred in it. Done to the
   **default** figures rather than as a `tnum` alternate set on purpose: this app
   draws no running text where proportional figures would be preferable, and
   doing it in the defaults means a module that forgets `Type.tabular` still
   cannot jitter.

Resulting tabular advance, which is what `_TierPane._digitAdvanceEm` in
`lib/shell/ui/level_select_screen.dart` is calibrated against:

| weight | advance |
|---|---|
| Regular (400) | 0.6514 em |
| Bold (700) | 0.6763 em |
| Black (900) | 0.6992 em |

## Weights, and how `FontWeight` lands on them

Three static weights are bundled — not five. Montserrat's Thin and Light are not
shipped because nothing in this app sets a weight below 500, and an unused face
is 50 KB of APK for nothing. Flutter resolves the weights the app *does* set to
the nearest bundled file:

| `FontWeight` used by `Type` | resolves to |
|---|---|
| w500 (`timer`, `cellDigit`, `statLabel`) | Regular 400 |
| w600 (`tileNumber`) | Bold 700 |
| w700 (`tileTitle`, `statValue`) | Bold 700 |
| w800 (`display`, `celebration`) | Black 900 |

## Coverage

380 glyphs: full Basic Latin plus Latin-1 and the punctuation the app uses
(en/em dashes, curly quotes, ×, …, ·) — verified present. There is no CJK, no
Cyrillic and no Greek beyond what Montserrat shipped. That is the correct trade
for §1: a missing glyph renders as tofu rather than causing the web engine to
fetch a Noto fallback from `fonts.gstatic.com` at runtime.
