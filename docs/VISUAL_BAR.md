# VISUAL_BAR.md — the standard for the visual refinement pass

This document is the bar. Builders build against it; critics judge screenshots against it.
Every numbered item in §4 is written so that a person holding a screenshot can answer **yes**
or **no** with no interpretation. If you find yourself writing "feels premium" in a review,
find the numbered item instead.

Reference library lives at `docs/reference/`. Read `docs/reference/INDEX.md` and then the
images themselves. Every hex value in §2 was sampled by eye from a named file in that library
and every contrast ratio in §2 was computed (WCAG 2.x relative luminance) against this app's
actual surface tokens, not estimated.

---

## 0. Constraints that override everything below

These are not style. Violating one fails the round regardless of how good the screenshot looks.

0.1 **Never run `flutter test`, `flutter build` or `flutter analyze`.** Stale `flutter_tester`
processes hold `build/native_assets/windows/sqlite3.dll` and concurrent runs crash each
other. A single Capture stage runs tests for everyone. Write code, read code, stop.

0.2 **Every colour comes from `lib/shell/theme/tokens.dart`.** Zero `Color(0x…)` literals in
any widget, painter or module. This includes confetti, sunburst rays, star fills and press
states. If you add a field to `PuzzleTokens`, you must add it to **both** `copyWith` and
`lerp` — both are exhaustive by hand and a missed field is a silent theming bug that only
shows up during a light↔dark transition.

0.3 **Zero new network calls. Zero new pub dependencies.** No confetti package, no Lottie, no
Rive, no `flutter_animate`. Confetti, sunbursts, curves and particles are a `CustomPainter`
plus one `AnimationController`. If you think you need a package, say so in your report and
hand-roll it anyway.

0.4 **Do not touch the `ExcludeSemantics` wrapper in `MaterialApp.builder`** (`lib/shell/app.dart`).
Removing it makes Windows release builds access-violate seconds after launch.

0.5 **Do not reintroduce `|| conflicts.contains(index)` into the Sudoku cell text colour.**
Red means WRONG and nothing else. `test/sudoku_marking_test.dart` locks this down.

0.6 **Do not replace raw `Listener` input with pan recognisers anywhere.** `onPanStart` reports
where a drag was *recognised* (~18 logical px in), and a scrollable beats a child's pan in
the gesture arena. That bug shipped twice — Word Search trace and Nonogram paint.

0.7 **All motion respects `MediaQuery.of(context).disableAnimations`.** See §3.5. Haptics go
through `settings.haptics`; sound through `settings.sound`. Never fire either unconditionally.

0.8 **283 existing tests must keep passing.** If a design change genuinely obsoletes a test's
expectation, update the test *and* say loudly in your report which one and why. Never delete
a test to make something pass.

0.9 **Phone-first: 375×812 logical is the target.** Every layout defect this project has
shipped was invisible at desktop size.

0.10 **No tracing.** Do not lift any reference app's logo, wordmark, illustrations, icon set or
mascot. Match the craft — spacing, weight, motion, colour discipline. Nothing else.

0.11 **The app is free, fully offline, no sign-in, no ads, no network permission.** Nothing in
the UI may imply otherwise. See §5.3 for the exact reject list.

---

## 1. What we are matching, and what we are not

### 1.1 CRAFT HOUSE — Zach Gage / Jack Schlesinger — governs BOARD FEEL

`good-sudoku/00.png` is the thesis: a nine-by-nine board that runs **edge to edge with no app
bar at all**, drawn with almost no gridlines — cell parity is carried by a two-tone
checkerboard tint (`#FFFFFF` / `#EAEAEA`) and only the 3×3 separators are drawn, as a ~2px
mid-grey. Every control lives inside a single **saturated flat slab** at the bottom occupying
roughly a third of the screen. No timer. No score. No counters. `knotwords/00.png` goes
further: the grid is a physical object — thick black border, hard offset shadow with zero blur,
one chamfered corner — sitting on a flat cyan field, with three line weights encoding three
different rule boundaries (heavy solid / square-dotted / hairline). `good-sudoku/05.png` shows
the type discipline: the home screen has no cards, no icons and no tiles; the mode list is
three enormous navy words on flat mint.

**We match:** flat colour with no gradient on the play surface; structure drawn heavier than
content; three deliberate line weights; type scale pushed far past comfortable; the board
owning the screen with controls colour-blocked into one region; provenance kept visible after
a cell is filled (`knotwords/02.png` leaves the clue letters as grey ghosts in the corner of a
solved cell); one flat colour carrying the whole state instead of badges.

**We do not match:** their commercial model, their typefaces (unidentified — do not guess a
name, match the letterform description in §4.3), their mascot, their em-dash-only punctuation
habit, or their refusal to celebrate. `knotwords/04.png` is the craft house win moment — the
same board with the field flipped to gold, no overlay, no dialog. That is beautiful and it is
**not what the owner asked for.** We take the craft house's *restraint on the board* and the
celebration house's *energy at the win*.

### 1.2 CELEBRATION HOUSE — Easybrain — governs COMPLETION

`sudoku-com/05.png` and `nonogram-com/05.png` are the two win screens in the library and they
are the same screen twice: full-bleed saturated blue, a low-contrast **radial sunburst** of
alternating wedges behind everything, **pastel confetti** drifting across the whole frame
(rectangles, not circles, arbitrary rotation, roughly 5×8 dp), "Level Completed!" in heavy
white, and — the portable idea — **your own finished work presented on a white rounded card
with a soft drop shadow**. In `sudoku-com/05.png` the solved grid keeps your entries blue and
the givens black so you can read what you contributed. In `nonogram-com/05.png` the reward is
the picture you uncovered, named on a pill that overlaps the card's bottom edge. Neither needs
a server, another player or a purchase.

**We match:** the sunburst; the confetti; the finished board handed back on a card; the
single-word-scale headline; the colour confidence (`sudoku-com/02.png` runs a saturated blue
behind white cards without flinching, and every difficulty card carries a real miniature of a
board instead of a description).

**We reject outright, at any size:** the streak brag and "See All" statistics teaser
(`sudoku-com/05.png`), "Added to My Collection" / "Today's Goals" quest tiles / the 8h 27m
reset timer / the locked Secret Level (`nonogram-com/05.png`), other players' names and
"Ends in: 7d 23h" (`nonogram-com/02.png`), the dated daily-challenge calendar
(`nonogram-com/01.png`, `07.png`), the timed seasonal event (`nonogram-com/03.png`), and every
consumable — hint-count badges, life/heart budgets, mistake limits (`sudoku-com/00.png`,
`nonogram-com/00.png`, `good-sudoku/02.png`).

Two ideas from the negative screens survive and should be used. The **thumbnail-grid-as-
collection** layout of `nonogram-com/01.png` is the right shape for a purely local "levels you
have finished" gallery — strip the month name, the dates, the trophy and the 31/31 counter and
it is honest. The **lock-and-unlock progression tiles** of `nonogram-com/03.png` are the right
shape for level select, because our locks are earned by play, not bought.

### 1.3 The division of labour, restated

**LOUD CHROME, CALM BOARDS.** Home, level select and the completion moment get real colour,
motion and celebration. The play surface stays quiet, high-contrast and readable —
micro-feedback only. Do not relitigate this.

---

## 2. The palette

### 2.1 What exists today (read before extending)

`lib/shell/theme/tokens.dart` ships six user-selectable accents as `AccentOption(id, label,
light, dark)` — a deliberately separate hue per brightness, because one hue cannot pass AA
against both `#FFFFFF` and `#121212`. Light accents sit around L\* 35–40 (`#2F55C4`, `#11635F`,
`#7A3391`, `#9E4318`, `#2B6330`, `#4A4A4A`); dark accents around L\* 75–80 (`#93AEF7`,
`#5CCFC4`, `#D09BE3`, `#EE9668`, `#7FC788`, `#B4B4B4`). Surfaces are `#FFFFFF` / `#F6F6F7`
(light) and `#121212` / `#1E1E20` / board `#16161A` (dark).

The seven game colours below are a **genuine extension of that system, not a replacement.**
Same shape (`light` / `dark` pair per identity), same luminance bands, same discipline. The
user's chosen accent still governs interactive chrome — buttons, switches, focus. The game
colour governs *identity*: which game am I looking at, which field floods the celebration.

### 2.2 The seven game identities

Add to `tokens.dart` as a const table (`GameIdentity`), keyed by the module id already used by
`lib/shell/registry/registry.dart`. Four values per game:

- **ink (light)** — the identity colour as text/outline on light surfaces. AA ≥ 4.5:1 on both
  `#FFFFFF` and `#F6F6F7`.
- **ink (dark)** — same job on dark surfaces. AA ≥ 4.5:1 on both `#121212` and `#1E1E20`.
- **field** — the flat identity colour. Large areas only: home tile, level-select fill,
  celebration flood. Identical in both themes, because a flat field is not text.
- **onField** — the only ink permitted on top of that field. AA ≥ 4.5:1 against it.

| Game | ink (light) | on #FFF / #F6F6F7 | ink (dark) | on #121212 / #1E1E20 | field | onField | ratio |
|---|---|---|---|---|---|---|---|
| Sudoku — **Gold** | `#7A5200` | 6.92 / 6.41 | `#F5C24A` | 11.33 / 10.06 | `#F5B921` | `#101014` | 10.71 |
| Word Search — **Cyan** | `#0B6472` | 6.82 / 6.31 | `#6FD6E6` | 11.09 / 9.86 | `#4FCDE0` | `#101014` | 10.07 |
| Nonogram — **Violet** | `#5B4BC4` | 6.46 / 5.99 | `#A79BF0` | 7.66 / 6.81 | `#6E61C6` | `#FFFFFF` | 5.01 |
| Kakuro — **Green** | `#24713F` | 5.98 / 5.54 | `#6FC98A` | 9.28 / 8.24 | `#2A7C4C` | `#FFFFFF` | 5.14 |
| Minesweeper — **Crimson** | `#B3122B` | 6.91 / 6.40 | `#FF8A92` | 8.30 / 7.37 | `#C8102E` | `#FFFFFF` | 5.88 |
| Cryptogram — **Orange** | `#A8480A` | 5.84 / 5.41 | `#F29A5C` | 8.52 / 7.57 | `#C74A0B` | `#FFFFFF` | 4.76 |
| Jigsaw — **Blue** | `#2450B8` | 7.21 / 6.67 | `#8FB0F5` | 8.65 / 7.68 | `#2563C9` | `#FFFFFF` | 5.67 |

**Where each came from — sampled by eye from the named file:**

- **Gold `#F5B921`** — the number-pad slab in `good-sudoku/00.png` (`≈#FFC500`) reconciled with
  the solved field in `knotwords/04.png` (`≈#F0B429`). Gold is the single most confident colour
  in the whole library and it belongs to our flagship game.
- **Cyan `#4FCDE0`** — the flat field behind the grid in `knotwords/00.png`.
- **Violet `#6E61C6`** — the mid-play field in `knotwords/03.png` (`≈#7A6FCC`), darkened one
  step so white ink clears 4.5:1 on it. Nonogram gets violet because `nonogram-com/00.png`'s
  reveal art is dominated by magenta-violet.
- **Green `#2A7C4C`** — the mint menu panel in `good-sudoku/05.png` (`≈#A9DCBB`). That mint is a
  *field-for-dark-ink* colour; ours is a *field-for-white-ink* colour, so it is the same hue
  taken several steps down in value. Kakuro, the arithmetic game, gets the ledger colour.
- **Crimson `#C8102E`** — the hearts in `nonogram-com/00.png` (`≈#F5333F`), deepened to pass.
  Minesweeper is the only game where danger red is honest.
- **Orange `#C74A0B`** — the banner field in `nonogram-com/02.png` (`≈#D6540E`).
- **Blue `#2563C9`** — the win-screen field in `sudoku-com/05.png` and the card gradient in
  `sudoku-com/02.png`. Jigsaw gets it because Jigsaw's completion is a picture on a card, which
  is exactly `nonogram-com/05.png`'s composition.

Note the deliberate spread: gold, cyan, violet, green, crimson, orange, blue puts seven hues
around the wheel with no two adjacent. **A critic must be able to name the game from the tile
colour alone with the label covered.** If two tiles read as "kind of blue", the palette failed.

### 2.3 Confetti palette

Sampled from `sudoku-com/05.png`, where the confetti is **pastel and lighter than the field**,
not more saturated than it. Six colours, rectangles only, never circles, never stars, never
emoji:

`#FFB3C6` pink · `#FFE04D` yellow · `#9DEFC4` mint · `#CBB6FF` lavender · `#DDE9F7` ice ·
`#8FE38C` lime

Against the **Blue** celebration field `#2563C9` these compute at 4.61 / 4.32 / 4.20 / 3.65 /
3.38 / 3.15 — all comfortably visible. Against the **Gold** field `#F5B921` they compute at
1.44 / 1.35 / 1.32 / 1.14 / 1.06 / 1.01, i.e. **invisible.**

Hence the rule, which is checkable: **every confetti colour must sit at ≥ 2.5:1 against the
celebration field it is drawn on.** For the two light fields (Gold, Cyan) that forces a second,
darker confetti set: `#2B2B33` (7.92 on gold), `#D6294A` (2.77), `#6E4BD6` (3.25), `#2563C9`
(3.20). Both sets live in tokens; the celebration picks by field luminance. A screenshot of the
Sudoku win with pale confetti on gold is an automatic reject.

### 2.4 Sunburst

`sudoku-com/05.png` and `nonogram-com/05.png` both use a radial wedge fan behind everything,
centred slightly above the card. Measured character: roughly 36–40 alternating wedges, and the
contrast between wedge and field is **very low** — a light ray on the blue field computes at
about **1.19:1**. That is the whole trick: it reads as light, not as stripes.

**Token rule: the sunburst ray must sit between 1.10:1 and 1.35:1 against its field.** Above
1.4:1 it becomes a pinwheel and looks like a discount-store banner. Below 1.06:1 it is not
worth drawing. Suggested ray colours: gold field `#F5B921` → `#FFC943` (1.16), blue field
`#2563C9` → `#2E70D8` (1.19), violet field `#6E61C6` → `#7D70D6` (1.23).

### 2.5 Board wash (this is the CRAFT-house number)

Contrast on the play surface is **bimodal**: content is 12–21:1 and state is 1.0–1.2:1, with
**nothing in between.** They never use a mid-contrast grey to mean "sort of important". This is
measurable and it is the single strongest signal that a board was designed rather than
assembled.

- Selection peer wash, light: `#EDF1F9` on board `#FFFFFF` = **1.13:1**.
- Selection peer wash, dark: `#1D1F26` on board `#16161A` = **1.10:1**.
- Givens ink `#1A1A1C` on white = **17.38:1**. Player entry (Jigsaw blue) `#2450B8` = 7.21:1.
- Error `#B3261E` on white = 6.54:1; dark `#F2938C` on `#16161A` = 8.01:1.

**Nothing on a play surface may land between 1.4:1 and 6:1 against the board.** If you need a
third state, change *weight* or add an *overlay mark*, not opacity. `good-sudoku/03.png` shows
the model: three note states in one cell — plain grey light-weight, accent cyan **bold**,
crossed-out grey with a pale pink 45° stroke over it. Weight and overlay carry the information
redundantly with colour, and nothing ever moves.

---

## 3. Motion tokens

Add to `tokens.dart` as `abstract final class Motion`. Real values, no magic numbers at call
sites. `Cubic` in Flutter permits y outside [0,1], so the overshoot curves below are legal as
written and need no package.

### 3.1 Durations

```dart
static const press     = Duration(milliseconds:  90);  // press-down / press-up state
static const settle    = Duration(milliseconds: 160);  // correct-entry squash-settle
static const traverse  = Duration(milliseconds: 200);  // selection moving cell to cell
static const enter     = Duration(milliseconds: 300);  // one element arriving
static const panel     = Duration(milliseconds: 500);  // card / sheet / panel arriving
static const countUp   = Duration(milliseconds: 800);  // time or star tally counting
static const confetti  = Duration(milliseconds: 2400); // full particle life
static const exit      = Duration(milliseconds: 300);  // everything leaving
```

`settle` at 160 ms is read off the official Knotwords demo GIF, where entering letters render
as three consecutive 50 ms frames of vertical squash before reaching full height. Treat it as
measured-from-recording, right order of magnitude, not gospel. `traverse` at 200 ms is the
selection-move interval in the same GIF. `exit` is uniformly half the entrance, which is
standard and correct.

### 3.2 Curves

```dart
static const standard  = Cubic(0.20, 0.00, 0.00, 1.00); // Easing.standard — everyday
static const enterC    = Cubic(0.05, 0.70, 0.10, 1.00); // Easing.emphasizedDecelerate
static const exitC     = Cubic(0.30, 0.00, 0.80, 0.15); // Easing.emphasizedAccelerate
static const pop       = Cubic(0.23, 1.56, 0.57, 1.24); // measured off sudoku.com's win CSS
static const settleC   = Curves.easeOutCubic;           // Cubic(0.215,0.61,0.355,1.0)
static const fall      = Curves.linear;                 // confetti descent + alpha
```

`pop` is the workhorse overshoot from sudoku.com's own stylesheet, used there for numbers,
icons and checkmarks; its peak lands around **1.15**, and their other reveal keyframes peak at
1.10–1.20 with the peak at 55–70% of the duration. **That 1.10–1.20 range is the house limit
for overshoot in this app.** Anything that peaks above 1.25 reads as a mobile-game reward chest.

**Banned outright:** `Curves.elasticOut` and `Curves.bounceOut`. Multiple visible bounces is
precisely the failure mode on the hundredth level. There is no `Easing.emphasized` in Flutter —
if you want M3 emphasized it is `Curves.easeInOutCubicEmphasized`, a `ThreePointCubic`. Writing
`Cubic(0.2, 0.0, 0.0, 1.0)` and calling it emphasized means you actually wrote *standard*.

### 3.3 Celebration timeline

t = 0 is the frame the completion surface mounts. Every number here is a token, not a literal.

| t (ms) | Beat | Duration | Curve |
|---|---|---|---|
| 0 | **Pre-beat stillness.** Board frozen, nothing moves. | 70 | — |
| 70 | Field floods / backdrop dims | 400 | `standard` |
| 180 | Solved-board card arrives, from `scale .92` + `translateY 24` | `panel` 500 | `enterC` |
| 400 | Confetti burst — **one emit, never re-emit** | `confetti` 2400 | `fall` |
| 520 | Headline word | `enter` 300 | `enterC` |
| **650** | **Primary button hit-testable.** Non-negotiable. | 250 | `standard` |
| 700 | Star 1: scale 0 → 1.15 → 1.0 | `enter` 300 | `pop` |
| 920 | Star 2 (220 ms stagger) | `enter` 300 | `pop` |
| 1140 | Star 3, +8% peak | `enter` 300 | `pop` |
| 1450 | Stat rows, from `translateY 32` | `panel` 500 | `enterC` |
| dismiss | Everything leaves together | `exit` 300 | `exitC` |

The 70 ms pre-beat is the one thing borrowed from Vlambeer's screenshake talk and it is the
only thing worth borrowing: a beat of stillness makes the burst land harder. **Screenshake,
camera kick and hit-pause on the board are all wrong here** — they encode violence, and this is
a puzzle app somebody opens to relax.

**Actionable before ornamental.** The button is live at 650 ms while confetti runs to 2400 ms.
Nothing after t = 1450 ms is load-bearing. **Tap anywhere fast-forwards the controller to 1.0**
rather than cancelling it, so a skipping player lands on the settled state and never a
half-drawn one.

### 3.4 Haptics and sound

Both gated: haptics through `settings.haptics`, sound through `settings.sound`. Never fire
either unconditionally, and never fire either when `disableAnimations` is true.

| Event | Haptic | Notes |
|---|---|---|
| Cell / key selected | `selectionClick` | |
| Correct entry | `lightImpact` | |
| Wrong entry | **none** | The annotation is the feedback. See §4.3.7. |
| Star 1, Star 2 | `lightImpact` | |
| Star 3 | `mediumImpact` | light-light-medium reads as a cadence; three identical mediums in 450 ms is unpleasant |

`heavyImpact` is a no-op on Android below API 23, so never build a beat that only reads via
heavy. If sound is added, star pitch rises per star — that single trick turns three identical
events into a phrase with a resolution.

### 3.5 Reduce motion — mandatory behaviour

When `MediaQuery.of(context).disableAnimations` is true:

1. Every `AnimationController` is constructed with `Duration.zero` **or** has `.value = 1.0`
   set before first paint. No controller may be left running.
2. The confetti painter emits **zero particles** and the widget is not inserted at all.
3. The sunburst does not rotate. It may still be painted static.
4. Stars are drawn at their settled size — no pop, no stagger.
5. The board settle animation on a correct entry does not run; the digit appears at full size.
6. No haptic and no sound fires.
7. Everything still reaches its **end state**, so a reduce-motion screenshot is visually
   identical to a settled full-motion screenshot. A critic will compare the two.

---

## 4. Per-surface acceptance criteria

Each item is checkable from a static screenshot at 375×812, or by reading a named file.

### 4.1 Home screen and level select — `lib/shell/ui/home_screen.dart`, `lib/shell/ui/level_select_screen.dart`

1. **Every game tile carries its §2.2 field colour as a flat fill.** With the labels covered, a
   critic can name all seven games from colour alone. Derived from `good-sudoku/00.png` /
   `02.png` / `knotwords/00.png` / `03.png` / `04.png`, where the same two screens re-flood with
   one flat colour and the palette carries the state.
2. **No gradient anywhere on home or level select.** Not a subtle one, not a 4% vertical wash,
   not a "depth" overlay. Flat fills only. The single permitted gradient in the entire app is
   the celebration sunburst (§2.4), and that is wedges, not a linear ramp.
3. **The title on home is ≥ 34 logical px at 375 width, weight ≥ 700, and is the largest thing
   on the screen.** `good-sudoku/05.png` sets mode words at roughly 30% of screen width in cap
   height with no cards, no icons and no tiles behind them. We keep tiles, but we push the type.
4. **Tile labels sit on `onField`, never on a scrim, never on a translucent black bar.** If a
   label needs a scrim to be legible, the field or the label is wrong.
5. **No decorative illustration, no stock icon set, no emoji inside a game tile.** A per-game
   mark drawn from that game's own board geometry is welcome (a 3×3 fragment, a clue capsule, a
   piece outline). A generic puzzle-piece clipart is a reject.
6. **Level-select cells are the game's field colour, and completed / unplayed / locked are
   distinguished by fill, not by an added badge.** Solid field = done, outlined = available,
   `textDisabled` outline = locked. `nonogram-com/03.png` is the shape reference for
   lock-and-unlock tiles; strip its countdown pill.
7. **The star row on a level-select cell uses the game's ink token, not amber-for-everyone.**
   `lib/shell/ui/widgets/indicators.dart` `StarRow` is the one place to change.
8. **No countdown, no date, no "today", no calendar, no month name, no streak sentence, no
   other person's name, no lock that implies purchase, no ad slot, no share button.** Compare
   against the reject list in §1.2. A critic will scan the screenshot for all of these first.
9. **At 375 px width the home grid shows at least four games without scrolling.** The existing
   `childAspectRatio`-by-column-count logic exists because at one column the desktop ratio made
   each tile over 200 dp tall and a phone showed three games. Do not regress it.
10. **Level-select tier tabs, level numbers and any time figure use `Type.tabular`.** Digits
    must not jitter between states.

### 4.2 Completion celebration — new surface, replacing `_CompletionSheet` in `lib/shell/ui/game_scaffold.dart`

11. **The field floods with the completing game's §2.2 field colour, full-bleed, edge to edge,
    behind the status bar.** Not a dialog on a dimmed scaffold. `sudoku-com/05.png` and
    `knotwords/04.png` agree on this from opposite directions: the world changes colour.
12. **A radial sunburst is present, centred slightly above the card, at 1.10–1.35:1 against the
    field** (§2.4). Measurable from the screenshot by sampling a ray against a gap.
13. **The player's own finished board is presented on a card**: white in light theme
    (`surface`), `surfaceRaised` in dark; corner radius 8 (`Radii.medium`); one soft drop
    shadow; the board inset from the card edge by `Space.md`. Straight from `sudoku-com/05.png`.
14. **On that card, the player's own entries are drawn in the game's ink colour and the givens
    in `textPrimary`.** This is the single most portable idea in the reference library — it
    hands your work back as the trophy and needs no server, no other player and no purchase.
    Games with no given/entered distinction (Jigsaw, Word Search) present the completed artefact
    instead: the assembled picture, the grid with every word struck through.
15. **Confetti is rectangles only** — width ≈ 5 dp, height ≈ 8 dp, arbitrary rotation, six
    colours from §2.3, **every one ≥ 2.5:1 against the field.** No circles, no stars, no ribbons,
    no emoji, no image assets.
16. **Confetti physics, checkable in code:** particles seeded **once** in `initState` with a
    fixed-seed `Random`, never inside `paint()`; a single `AnimationController` drives a
    normalised `t ∈ [0,1]`; vertical displacement is **quadratic** in `t` (gravity is an
    acceleration — linear `dy` makes confetti drift instead of fall); alpha fades **linearly
    across the whole life**, not as a late cliff; the painter takes the controller via
    `super(repaint:)` and returns `false` from `shouldRepaint`, so no widget rebuild happens per
    frame. Particle count 40–60 for an everyday level completion.
17. **One emit. No re-emitting emitter.** Continuous emission is what makes repeat viewing
    exhausting — the motion never resolves and the eye never rests.
18. **The primary button is hit-testable by 650 ms** while the confetti still runs to 2400 ms.
    Verifiable by reading the timeline code against §3.3.
19. **Tapping anywhere fast-forwards to the settled state** rather than dismissing or cancelling.
20. **The headline is one or two words, large and heavy.** "Solved." / "Level Complete". No
    player name, no difficulty in the headline, no exclamation stack, no "Congratulations, you
    are amazing!". The scoreboard carries the substance; the headline carries the emotion.
21. **Exactly two or three stat lines, and every one is local and factual**: time, mistakes,
    stars. No score, no rating out of five stars beyond our own §5 stars, no comparison to
    anybody, no delta chip against your own history dressed up as competition
    (`sudoku-com/03.png` green ▲ chips are borderline — a plain "best: 04:12" line is honest, a
    green rising arrow is a nudge).
22. **No "come back tomorrow", no streak, no next-reward tease, no locked bonus, no collection
    counter, no ad, no rate-this-app prompt, no share sheet.** Any one of these is an automatic
    reject regardless of how the rest looks.
23. **Stars pop with `Motion.pop`, 220 ms stagger, peak ≤ 1.20.** Read it off the code.
24. **The completion surface is reachable and dismissible with the keyboard on desktop** and does
    not trap focus. Existing behaviour must not regress.
25. **Tiering, for anti-fatigue:** an everyday completion gets the 40–60 particle burst. A
    *milestone* (last level of a tier, first three-star on a tier) may get 90–120 particles and
    a second emitter ±25° apart. **Nothing gets a second wave.** Copying Easybrain's structural
    fix — cheap effect for the common case, expensive one for the rare case — matters far more
    than tuning any single animation.

### 4.3 Board micro-feedback — all seven modules under `lib/games/`

26. **No new persistent chrome appears on any board.** No timer where there was none
    (`showsTimer` governs pause and overflow — see `test/play_chrome_test.dart`), no score, no
    counter, no badge, no progress bar. `good-sudoku/00.png` has literally nothing above the
    board.
27. **Selection is two-tier.** The active cell is loud — solid accent fill. The peers (row,
    column, box; the active word run; the active clue line) are a wash measured at **1.10–1.18:1
    against the board** (§2.5). `knotwords` uses one hue at two intensities roughly 20× apart in
    contrast; `sudoku-com/01.png` does the same job with three tints of one blue and **no
    borders anywhere**.
28. **Nothing on the board sits between 1.4:1 and 6:1 against the board colour.** Sample any
    state fill in a screenshot and check. This is the bimodal rule and it is the sharpest single
    test in this document.
29. **Press state is a fill change only, ≤ 90 ms, with no scale, no elevation and no Material
    ripple.** A default `InkWell` splash on a grid cell is the clearest possible tell that a
    board was assembled from stock widgets.
30. **A correct entry animates with a vertical squash-settle** — `scaleY` 1.18 → 0.94 → 1.0 over
    `Motion.settle` (160 ms), `settleC`. No colour flash, no particle, no sound by default, no
    scale on the cell itself. Read off the Knotwords demo GIF; it is the entire "every tap has
    weight" effect.
31. **Nothing on the board reflows, resizes or moves as a result of a state change.** Note
    states change by ink only. Unavailable controls stay exactly where they are. The one
    exception already shipped and stays: a Sudoku digit with all nine placed **leaves the pad**
    and its slot remains as a keyed empty placeholder — because keys must not shuffle under a
    thumb, and nine finished digits sharing one placeholder key crashed the lazy grid outright.
32. **A wrong entry is annotated, never blocked, never reverted, never modal, and never
    shakes.** Colour only, via the existing `error` token. The correction stays the player's
    job. Knotwords draws a hand-lettered scribble instead of red and blocks nothing; we keep our
    red because red-means-wrong is already locked down by `test/sudoku_marking_test.dart`, but
    the *non-blocking, non-punitive* half of that idea is mandatory.
33. **Structure is drawn heavier than content.** Grid boundary heaviest, rule boundary next,
    cosmetic cell divider hairline — three distinct weights, so a player learns the ruleset from
    the line weights without being told. `knotwords/00.png` uses solid-heavy / square-dotted /
    hairline for exactly this. Where a board has only two kinds of boundary, use two weights and
    say so in your report.
34. **Primary glyph occupies ~60% of its cell height** — measured at 59% in Good Sudoku and 63%
    in Knotwords, a cross-app constant. Annotations (pencil marks, clue letters, provenance
    ghosts) sit at roughly **20%** of the primary glyph. Measurable from a screenshot with a
    ruler.
35. **Input targets are larger than the marks they make.** Good Sudoku's keypad digit is 1.54×
    its grid digit. Pad keys ≥ 44 dp on the short axis at 375 width.
36. **Provenance survives.** Where a cell had a clue or a given, the fact stays visible after it
    is filled — Knotwords keeps the section letters as tiny grey ghosts in the corner of a solved
    cell (`knotwords/02.png`). Sudoku already distinguishes given from entered; keep it and make
    sure the distinction is legible at 375 width in a screenshot.
37. **Icon colour equals the mark it produces.** `good-sudoku/00.png`'s toolbar: the two
    abstract functions ("Undo", "Hint") are labelled with **words**; the three that make a mark
    are labelled with **that exact mark in that exact colour** — blue pencil makes blue notes,
    black pencil makes black notes, red stroke makes the cross-out. Our pencil / erase / mark
    buttons must obey this. An abstract glyph for a concrete mark is a reject.
38. **Toggle state is legible from across the room.** `sudoku-com/00.png` vs `04.png`: the Notes
    control carries a filled `ON` pill. Whatever we use, the on/off state must be readable in a
    375-px-wide screenshot without zooming.
39. **The board keeps the screen.** Controls colour-block into one region beneath it. No control
    floats over the board, and the board does not shrink when a hint or explainer appears —
    `good-sudoku/03.png` and `04.png` show the hint arriving as a full-width strip and then an
    expanding panel *in the same slot*, with the board never moving.
40. **Typeface forensics, since the reference faces are unidentified and we must not guess a
    name:** the family chosen for `Type.family` must be a geometric grotesque with tabular
    figures, self-hostable, with (a) a `7` with **no crossbar**, (b) a `1` with an angled flag
    and **no foot serif**, (c) a **closed** `4`, (d) large near-circular bowls on `6`/`8`/`9`,
    and (e) for the word games, a capital `I` with **full top and bottom crossbars** — without
    it a lone `I` in a white cell reads as a cursor or a grid line. Checkable by reading a
    screenshot of the board. If `Type.family` stays `null` this round, say so explicitly in your
    report; do not silently ship the platform default and call it a type decision.
41. **No running clock is added to any board.** Good Sudoku and Knotwords both record time and
    report it only at the end. Jigsaw already declines the clock via `showsTimer => false` and
    that is the model, not the exception.

---

## 5. What would make a critic reject it

### 5.1 The generic-AI-slop tells

- **A gradient where a flat colour belongs.** Purple-to-blue diagonal washes, "glassmorphism"
  frosted panels, a soft radial glow behind a headline, a 4% vertical sheen on a card. The craft
  house uses **zero** gradients on the play surface — `knotwords/00.png`'s entire field is one
  flat cyan — and the celebration house uses exactly one radial wedge fan. Anything else is slop.
- **Rounded corners above 8 px.** The project already forbids this (`Radii`). Pill-shaped
  everything is the house style of every generic Flutter template.
- **Material default components left visible.** An `InkWell` ripple on a grid cell, a default
  `FloatingActionButton`, an `ElevatedButton` with M3's default surface tint, `CircleAvatar` for
  a game icon. If a widget looks like it came out of the box, it did.
- **Emoji as iconography.** ⭐️🎉🏆 anywhere in the UI. `nonogram-com/05.png`'s ⏰ pill is one of
  the things we reject about that screen.
- **Drop shadows on everything.** One shadow on the completion card. Nothing else casts.
- **Icon sets that don't match each other** — a mix of outlined and filled Material icons in the
  same toolbar reads as unfinished.

### 5.2 Cheap-confetti tells

- **Circles, stars, or ribbons instead of rectangles.** `sudoku-com/05.png` is rectangles.
- **Confetti that hangs.** If gravity has not visibly won by ~400 ms into the burst, it reads as
  a screensaver. Quadratic `dy`, not linear.
- **Confetti you cannot see** — the pastel set on the gold field at 1.06:1 (§2.3). Or the
  opposite: fully saturated primaries on a saturated field, which vibrates.
- **A continuous emitter.** Motion that never resolves is exhausting by the tenth level, let
  alone the hundredth.
- **A late cliff-fade.** Fading alpha only in the last 20% pulls the eye back to the effect
  exactly when you want it gone. Linear across the whole life.
- **Per-particle timers, or `Random()` called inside `paint()`.** The latter re-randomises every
  frame and produces static noise, not confetti. Both are visible in code review.
- **Confetti blocking input**, or a "Next" button that only becomes tappable when the animation
  ends.
- **`Curves.elasticOut` or `Curves.bounceOut` on anything.** Multiple visible bounces is the
  hundredth-level failure in one line of code.
- **Overshoot peaking above 1.25.** The measured house range is 1.10–1.20.

### 5.3 Dishonesty tells — these are the fastest rejects in the document

The app is free, fully offline, no sign-in, no ads, no network permission at all. If a
screenshot contains any of the following, the round fails on that item alone:

- Another human being's name, avatar, rank or score.
- A countdown, a timer to an event, "ends in", "resets in", a daily-challenge calendar, a date.
- A streak count, a "don't break your streak" line, a "come back tomorrow" nudge.
- A locked item whose unlock condition is anything other than playing the levels we ship — no
  "watch a video", no "unlock with 500 coins", no Secret Level tease.
- A consumable: a hint counter that reads as currency, a life budget, a mistake limit presented
  as a resource to spend.
- Anything shaped like an in-app purchase — a price, a "Pro" badge, a store icon, an upsell card.
- A share button, a rate-this-app prompt, an account or sign-in affordance, a cloud-sync glyph.
- A "See All Statistics" teaser that implies a server-backed profile.

We do keep stars (they are §5's local quality score), mistakes (already shown), hints (already
present) and time (recorded, reported at the end). The line is: **a local fact about your own
play is honest; a pressure mechanic is not.**

### 5.4 Legibility tells

- **Any colour on a play surface between 1.4:1 and 6:1 against the board.** The mid-contrast
  grey doing quiet work is the signature of a board that was not designed.
- **A wash so strong the digit under it becomes hard to read.** The peer wash is a whisper at
  1.13:1, not a highlight.
- **Colour as the only channel for a state.** Weight, position or an overlay mark must carry it
  redundantly, exactly as Good Sudoku's accent notes are cyan **and bold** while plain notes are
  grey **and light**.
- **Text on a field that fails 4.5:1** — check every label against the `onField` values in §2.2.
- **A light-only or dark-only design.** Every screenshot must be captured in both themes and
  both must pass. `accentMuted` differs between themes (0.14 vs 0.20 alpha) for exactly this
  reason.
- **Digits that jitter** between states because `Type.tabular` was not applied.

### 5.5 Exhaustion tells — the hundredth-level test

Ask of every animation: *would I still want this on the hundredth level?*

- Anything longer than 500 ms that the player must **wait through** rather than skip past.
- A screenshake, a camera kick, or a hit-pause on the board. Those encode violence. This is a
  puzzle app.
- A sound or haptic on every keystroke that cannot be turned off — both are already gated by
  settings and must stay gated.
- Three identical medium haptics in half a second. Light-light-medium is a cadence; three
  mediums is a buzz.
- A celebration that must be dismissed. It should be **actionable in 650 ms** and leave on a tap.
- Motion that reflows layout, so the player's thumb lands somewhere different each time.

---

## 6. What a critic is handed

For each surface, capture at **375×812 logical**, in **both light and dark**, and additionally
for the completion surface, one capture with **reduce-motion on** (which must be visually
identical to the settled full-motion frame — §3.5.7).

Minimum set: home; level select for at least two games with visibly different field colours;
one board per game at rest; one board with a cell selected showing the two-tier wash; one board
showing a wrong entry; one completion at t ≈ 900 ms (mid-star-pop); one completion settled.

A critic who cannot answer an item in §4 from that set should say which capture is missing
rather than guessing.
