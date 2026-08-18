# Visual design — rules

Pull this before touching theme, chrome, or anything about how the app looks.

## The standing decision: loud chrome, calm boards

Home, level select and the completion moment get real colour, motion, personality and
celebration. **The play surface itself stays quiet** — high-contrast, readable, micro-feedback
only (press states, snap, a settle animation on a correct entry). A busy board is a board you
cannot concentrate on.

This deliberately relaxes §10's "no decorative flourish" **for chrome only**. Board radii and
spacing keep their original small values. Chrome-only tokens are named so it is obvious which
is which.

## ⛔ Colours come from `PuzzleTokens` only

Never hardcode a `Color` in a widget. This is §10, and it is why the palette is swappable.
Everything new flows through `PuzzleTokens` — and `copyWith` and `lerp` must be updated to
match, because a missed field there breaks theme animation silently.

Accents have separate light and dark variants because one hue cannot pass AA against both
`#FFFFFF` and `#121212`.

## The bar

- `docs/VISUAL_BAR.md` — the written standard.
- `docs/reference/` — 29 real in-game screenshots from the App Store / Play Store listings
  (Good Sudoku, Knotwords, Sudoku.com, Nonogram.com), catalogued in `INDEX.md`.
  Board feel is judged against the Gage games; celebration against Easybrain.
- ⚠️ Some reference screenshots show features this app must never have — leaderboards, timed
  events, IAP, anything implying another human or a server. Mine them for visual language,
  reject the mechanics.
- ⚠️ Most carry a marketing banner strip at the top that is not game UI.

## ⛔ Do not put a centre-axis two-tone on a rating star

A "struck medal" facet was tried on the earned stars — the left half repainted in a lighter
tone, clipped at the vertical axis. It read as a **half star**, because a straight chord down
the centre of a five-point star is how half a star is drawn everywhere a rating appears. Three
earned stars under "A perfect run." looked like one and a half.

The face stays one flat tone. The rim stroke is all the definition the shape needs.

## Motion

All motion respects `MediaQuery.of(context).disableAnimations` — when true, animations jump to
their end state instantly. Haptics go through `settings.haptics`, sound through
`settings.sound`. Never fire either unconditionally.

Anything that plays on every level completion will be seen hundreds of times. If it would be
tiring on the twentieth viewing, it is wrong however good it looks once.

## Type

`Type.family` is `PuzzleSans` (see `android-and-offline.md` for provenance). `Type.tabular`
supplies tabular figures and is **required** for grids and timers so digits do not jitter.

### ⛔ A hand-built `TextStyle` carries no font family

Wherever it is. This has now bitten **twice**: the Kakuro clue painter (a `TextStyle` built
inside a `CustomPainter` inherits nothing from the theme) and a
`FilledButton.styleFrom(textStyle:)` on the Minesweeper loss screen, which rendered "Try again"
in the platform face.

**If a style is being constructed rather than copied from the theme, set the face explicitly.**

### ⛔ Never use the '⌫' character as an icon

This app deliberately ships **no font fallback** (that is part of the offline promise — a
fallback font is a network fetch). A glyph missing from the bundled face renders as *nothing*,
so on web the erase key was simply blank in Kakuro and Cryptogram.

Use `Icons.backspace_outlined`. The same reasoning applies to any character used as
iconography.

## Cross-cutting board rule: if the shell counts it, the board must show it

**Does any board let the shell count a mistake it never shows?** Re-run this question whenever
a game is touched. It has been wrong twice — Sudoku, then Nonogram, which was the last one.

Current state: Cryptogram and Word Search count none at all (deliberate — a wrong trace simply
does not match, and marking cryptogram letters would give the puzzle away). Minesweeper and
Kakuro both count and show. Sudoku and Nonogram now show.

## Measure contrast, do not eyeball it

Two defects here were "the feature does nothing" reports that were really "the feature is
invisible":

- Minesweeper's dug vs undug cells differed by **9 in 255** — under four percent, for the one
  distinction the entire game is played on. 35/255 after.
- Sudoku's same-digit highlight measured **20 in 255** from the peer wash. It is a real tint of
  the accent now (0.34 light / 0.42 dark).
- Kakuro clue sums were `surface` — white-on-grey (light) / near-black-on-grey (dark), both
  ~3.3:1, an AA fail on the numbers that ARE the puzzle. Now drawn in `textPrimary`, with a
  `clueWall` token darkening the dark-theme wall so the light ink clears AA. Measured 5.35:1
  light / 7.44:1 dark. (New token → `PuzzleTokens` field + constructor + `copyWith` + `lerp` +
  both themes, all five sites, or theme animation breaks silently.)

**"The setting does nothing" can mean "the setting is invisible."** Sample the actual pixels.

## Audit settings for readers

Whenever settings are touched: list every `GameSetting` and grep for something that reads it.
One toggle in the app did nothing at all, and two more did something invisible.
