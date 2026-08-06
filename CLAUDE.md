# Puzzle App — working notes

Flutter implementation of the shared shell described in *Puzzle App — Shared Shell
Specification v0.2*. Section references below (§3, §13, …) point at that spec.

## Status

**All seven games are in.** Phases 1–7 of §12 are complete: the shell, plus
Sudoku, Word Search, Nonogram, Kakuro, Minesweeper, Cryptogram and Jigsaw.
283 tests green, analyzer clean, 1,020 shipped levels verified by the CI gate,
Windows and web release builds run, Android built and installed on a real A42.

The TapCount and NoteJar stubs are **no longer installed** — Sudoku and Jigsaw
replaced them, as §12 requires. The files remain under `lib/games/` purely as
the fixture `test/db_test.dart` drives the shell against; they have no manifest
and never appear on the home screen.

This is a first complete pass, not a finished product. Each game works,
persists, and has verified levels, but none has been played for hours by a
human. Refinement per game is the next phase.

| Game | Tiers x levels | Verified by |
|---|---|---|
| Sudoku | 4 x 60 | unique solution + no guessing (technique ladder) |
| Word Search | 4 x 50 | each word placed once, no blocked word in the grid |
| Nonogram | 4 x 40 | line-solvable to completion, so unique |
| Kakuro | 3 x 40 | propagation-complete **and** exhaustive count == 1 |
| Minesweeper | 3 x 40 | no-guess from the opening, which opens a zero region |
| Cryptogram | 3 x 60 | corpus meets §13 spec; cipher is a round-tripping derangement |
| Jigsaw | free play | geometry, snapping and persistence unit-tested |

## Where things live

- **Source: `C:\Users\cwjoh\Claude\puzzle-app`** — not on E:.
  E: is exFAT, which has no reparse-point support, so Flutter's plugin symlinks
  fail there with `ERROR_INVALID_FUNCTION` and desktop builds cannot link. This
  was verified, not assumed: `windows\flutter\ephemeral\.plugin_symlinks` came
  out empty on E: and is populated on C:.
- **Builds/deliverables: `E:\Puzzle App\_build\`** — per the standing rule.
- Runtime database: application-support dir (`%APPDATA%\com.puzzleapp\puzzle_app`
  on Windows), *not* Documents, which is drift's default.

## Commands

```bash
flutter test
```

```bash
dart run tool/build_manifests.dart
```

```bash
dart run tool/build_manifests.dart --verify
```

```bash
flutter build windows --release
```

```bash
flutter build web --release --no-web-resources-cdn
```

```bash
flutter build apk --release --target-platform android-arm64
```

```bash
dart run tool/calibrate_sudoku.dart 40
```

`--verify` is the CI gate from §13: it re-generates and re-validates every
shipped seed and exits non-zero if a manifest no longer matches its generator.
Run it on every change to a generator or solver. It has already caught one real
bug (see "Things that will bite").

`--no-web-resources-cdn` is **not optional** — without it the web build fetches
CanvasKit from gstatic at runtime, which breaks §1.

`calibrate_sudoku.dart` prints the measured difficulty distribution per tier.
Re-run it and reset `SudokuGenerator.bands` whenever the generator changes;
the bands are calibrated numbers, not guesses.

## Per-game notes worth having before refining

- **Sudoku** — difficulty is measured by a technique ladder, not clue count. The
  harder tiers dig several times per seed and keep the hardest result.
  - **Refined 2026-08-04.** Wrong entries are now shown in the error colour. A
    wrong digit usually does not duplicate anything in its row, column or box,
    so the duplicate highlight left most mistakes looking identical to correct
    answers — while still silently costing the player a star. If the shell
    counts it, the board has to show it.
  - **Refined 2026-08-05 — red means WRONG, and nothing else.** A player put a
    digit in the only square it could go and the board called it wrong. The
    puzzles were not at fault: an independent audit
    (`test/sudoku_integrity_test.dart`, which deliberately shares no code with
    `SudokuSolver`) confirms all 240 shipped levels are legal, uniquely
    solvable, and never conflict under perfect play. The lie was in the
    marking. `_Cell` reddened any cell in `conflicts()`, i.e. any duplicate —
    but **two correct digits can never duplicate each other**, so a correct
    digit only ever clashes with a WRONG one. Every cell the duplicate check
    reddened on its own was innocent. Confirmed on the player's own board:
    a correct 1 at r4c7 shared row 4 with two wrong 1s and was painted red
    alongside them. The duplicate wash now only lands on a cell that is itself
    wrong. Do not put `|| conflicts.contains(index)` back into the text colour.
  - That defect compounds: a wrong digit left on the board poisons every
    deduction after it. It is reachable in one move on Easy level 0 — a single
    wrong entry can leave a unit where the only cells that *look* able to take
    a 1 are all cells whose true value is not 1. Hence the erase button.
  - **Erase is in the top bar** next to the pencil, as well as on the pad. The
    pad has always had a ⌫, but it is the tenth key of ten and players do not
    find it — this player asked for an erase button while one was already on
    screen. Both call `SudokuState.eraseSelected()`. It is undoable and, like
    undo, never refunds a mistake.
  - **A digit with all nine placed leaves the pad entirely** rather than greying
    out. Its slot stays behind as an empty placeholder, keyed per digit: the
    keys must not shuffle under a thumb, and nine finished digits sharing one
    placeholder key crashed the lazy grid outright
    (`'insertFirst || _childElements[index - 1] != null': is not true`).
  - The number pad counts each digit against the SOLUTION, not against what is
    on the board. Counting placements meant a single wrong copy could take a
    digit's tally to nine and grey its key out while a real home for it was
    still empty, locking the player out for a reason nothing explained.
  - Undo (button + ctrl/cmd+Z, 200 moves). It restores the board but **never
    refunds a mistake** — otherwise a player could try all nine digits on a cell
    and keep a clean sheet, and §5's star thresholds would mean nothing. History
    is deliberately not serialized; reopening a puzzle starts it empty.
- **Word Search** — the filler is re-rolled up to 40 times to avoid accidentally
  spelling a blocklisted word; without that, four in five Expert grids were
  thrown away.
  - **Refined 2026-08-04.** The trace is anchored with a raw `Listener`, not a
    pan recogniser. `onPanStart` reports where a drag was RECOGNISED, about
    eighteen logical pixels in, not where the finger went down — so the first
    letter of the word was dropped and a six-cell trace arrived as five and
    matched nothing. Do not put a pan recogniser back.
- **Nonogram / Kakuro / Minesweeper** — tier is board size, so the difficulty
  band is a consistency assertion, not a measurement. The real gate is
  solvability without guessing.
- **Nonogram refined 2026-08-04.** Painting is driven by a `Listener` on the
  whole grid, not per-cell pan recognisers. The grid sits inside two
  `SingleChildScrollView`s and a scrollable beats a child's pan in the gesture
  arena every time, so dragging across five squares painted exactly one — the
  primary input method for the game did nothing. Scroll physics are suppressed
  while a paint is in progress so the two do not fight.
- **Kakuro and Minesweeper needed no fixes.** Both are plain tap input with no
  drag or coordinate mapping, which is precisely where every other board broke.
- **Kakuro** was the hard one. Random fills give runs with middling sums and
  therefore many solutions — measured, 59 of 60 grids had five or more. Short
  runs (2-3 cells) and a low/high digit bias per row and column are what make it
  pin down. Do not "simplify" those back.
- **Cryptogram** — 212 original texts, no quotations, so no attribution or
  licence question. Tiers are length terciles, assigned by the corpus builder so
  they stay balanced however the lines were written.
  - **Refined 2026-08-04.** Letter tiles are `HitTestBehavior.opaque`. They were
    on the default `deferToChild`, which made the two-pixel gap between the
    answer box and the letter label — and the padding around both — dead space.
    A tap aimed at the middle of a letter, which is where people aim, hit
    nothing. Do not remove that behavior.
  - A letter is selected when the board opens. The board autofocuses for
    keyboard input, so with nothing selected the first key a player pressed was
    silently discarded.
- **`showsTimer` also governs pause.** `PlayScreen` derives the pause button
  and the three-dot overflow from it: a module that declines the clock has
  nothing to pause, so both disappear. Locked down by
  `test/play_chrome_test.dart`, with Sudoku as the control.
- **Jigsaw** — the only `FreePlayModule`. Interior edges are generated once and
  shared inverted, which is what makes pieces actually interlock. Board and tray
  are `CustomPainter`, never one widget per piece.
  - **Refined 2026-08-04.** All drag positions are passed around as GLOBAL
    coordinates and converted once, in `_toBoard`. They used to be mixed: the
    tray passed a global position into a board-local conversion, so every piece
    dragged out of the tray landed low by exactly the app bar height divided by
    the board scale. Board-originated drags were fine, which is why the unit
    tests never saw it. Do not reintroduce a local-coordinate path.
  - Pinch-zoom and pan are handled by a single `onScale` recogniser: one finger
    on a piece drags it, one finger on empty board pans the view, two fingers
    zoom about the focal point. `onPan` and `onScale` together would fight over
    the same pointers.
  - Piece outlines are cached on `JigsawState.piecePath`. Four cubics per piece
    rebuilt every frame was the obvious waste at 400 pieces.
  - **No running clock** (`showsTimer => false`). Time is still tracked and is
    reported on the completion sheet; it just does not tick at you while you
    work. Any module can decline it the same way.
  - **Preview is a three-way cycle**, not a toggle: off → full colour → faded
    guide → off. Full colour SUSPENDS placing, because dropping pieces onto an
    opaque copy of the finished picture is nonsense; the tray says so rather
    than just ignoring drags. The faded guide is a deliberate crutch you can
    build on top of. Sessions saved before the cycle reopen as the guide.
  - **The board opens fitted and only zooms in.** The fitted size is the floor;
    there is no zooming out past it.
  - Tray piece size is a player setting (Small/Medium/Large/Largest). Small is
    what it originally shipped as, and the tray height follows the tile. The
    control sits **on the tray**, next to Edges and Preview, as well as in
    Settings — a setting nobody can find is a setting that does not exist.
    That is what `ShellAccess.setSettingValue` was added for.
  - **The board cannot be nudged around at the opening size.** `_clampPan`
    centres whichever axis still fits and clamps the axis that overflows, so
    panning only becomes possible once zooming in has pushed part of the mat
    off-screen, and the mat never slides away into empty space.
  - **A loose piece dropped over the tray goes back in the drawer**, filed in
    piece order rather than appended. It used to slide *behind* the tray, which
    looked exactly like the piece had been swallowed. `_endDrag` checks the
    tray's own RenderBox before it does anything else.
  - **Depth is per-SIDE, not per-piece.** A piece in the drawer, in hand, or
    loose on the mat is an object: blurred drop shadow, diagonal gloss, and a
    bevel drawn as a stroke clipped to its own outline so only the inner half
    lands and the edge reads as a rounded lip. A **placed** piece is lit only
    where it still borders empty space — `JigsawState.isJoined` decides that
    per side, and `PieceShape.sidePath` supplies one side at a time. A side
    butted up against another placed piece gets nothing at all, so joined
    pieces melt into one continuous picture; the puzzle's outer frame is a
    straight cut and gets a clean hard line, not a lip. The face gloss stays
    off placed pieces entirely: a gradient per piece across an assembled region
    reads as patchwork. Side outlines are cached next to `piecePath` for the
    same §8 reason.
  - **⚠️ Pieces did not actually interlock until 2026-08-05.** `_edge` built its
    outward normal as `(-uy, ux)` — the negative of the real one for a
    clockwise trace — and then used `flip` to correct it, which fixed the
    bottom and left sides and left the top and right pointing inward. A tab and
    the socket it belongs in therefore bulged the SAME way, each into the
    other's territory. Assembled it looked fine, because two overlapping pieces
    draw the same picture twice; a pair that came out socket-to-socket left a
    hole through to the mat. It is `(uy, -ux)` with no flip now, and `flip`
    means only "this side is traced from the far end". Locked down by a test
    that samples both sides of every seam and demands they coincide — if you
    touch the tab curve, that test is the one that matters.
  - **The lattice wanders and the corners are filleted.** Vertices are pushed
    off the tidy grid (`JigsawCut.vertexJitter`), so rows and columns bend and
    no two pieces are the same rectangle underneath — a straight lattice is
    what made the cut look like graph paper. Vertices on the frame slide ALONG
    it but never off it and the picture's four corners are pinned, so the
    puzzle stays the shape of the photograph.
    - **An exact tiling cannot have four rounded corners.** Four pieces meet at
      every vertex and their corner angles must add to a full turn. A real
      die-cut puzzle resolves this the same way this does: the blade has a
      radius and there is a pinprick where four pieces meet. `PieceShape.corner`
      is 0.16 of the tab depth, which at any realistic piece count leaves a hole
      well under a pixel.
    - Because of the fillet, `sidePath` returns the shared cut ONLY — trimmed
      by the corner radius at both ends — and `pathFor` adds the corner arcs.
      The seam is shared; the fillets belong to the piece. Keep it that way or
      neighbours stop matching.
    - The drawing surface is inset by `marginFor` (tab + wander), not by the
      tab: a corner that has wandered carries its tab further out. Every
      painter and source rect uses the margin.
  - **The cut varies per edge** (`EdgeShape`): where the neck sits, how wide it
    is, how deep, and how far the head leans. Every tab identical read as
    machine-stamped and gave the player nothing to recognise a piece by. The
    shapes are DERIVED from the cut's own tab pattern, not stored — so the
    saved format is unchanged, puzzles cut before this get the varied cut the
    moment they reopen, and the same puzzle is always cut the same way. Both
    pieces sharing an edge read the same slot, which is what keeps the
    interlock exact. Shape is pure appearance: placement is grid arithmetic.
  - **The tiling test is the one that matters.** It samples the board and counts
    how many pieces claim each point: never two (a point exactly on a shared
    cut reads as inside both, so a genuine overlap has to survive being nudged),
    and under 0.5% uncovered, which is the vertex pinpricks. Together with the
    seam-coincidence test, that is what keeps the geometry honest — the tab
    enum being correctly inverted proves nothing, which is how the normal bug
    survived for months.
  - **Snapping needs a floor in SCREEN terms.** A fraction of a piece is the
    right rule for big pieces and a hopeless one for small: at 405 pieces the
    target worked out around eight screen pixels, well under a fingertip, so a
    piece dropped exactly where it belonged just sat there. The board passes
    `minimumSnap: 26 / scale` — a fingertip at any zoom — and `dropOnBoard`
    takes whichever is larger. The `snapTolerance` setting was also being
    ignored entirely (`JigsawState` hardcoded 0.25); it is wired now, and its
    default is 0.4.
  - **A piece cannot be slid off the mat.** `dropOnBoard` runs the target
    through `clampToBoard`, and `fromJson` clamps every loose piece on the way
    in, which rescues anything an older build already stranded. A piece parked
    past the edge sits under the chrome with nothing to grab and no amount of
    panning brings it back. The clamp accounts for the whole group so joined
    pieces are never pulled apart, and the live drag is deliberately NOT
    clamped — a piece has to be able to leave the mat visually on its way down
    to the drawer.

## Adding a game

1. `lib/games/<game>/<game>_generator.dart` — **pure Dart, no Flutter imports.**
   Extends `PuzzleGenerator`: `generate`, `validate`, `tiers`, `par`,
   `difficultyBandFor`. This is what the build tool runs, and it holds the solver
   that §9's runtime hints also need.
2. `lib/games/<game>/<game>_module.dart` — extends `LadderModule` (or
   `FreePlayModule`), delegates generation to the generator, owns the widgets.
3. Register it in `lib/shell/registry/registry.dart` and in `generators` in
   `tool/build_manifests.dart`.
4. `dart run tool/build_manifests.dart` and commit the manifest.

Nothing in `games/` may import another game (§2). The registry is the seam.
Modules reach the shell only through `ShellAccess`, never the database directly.

## Things that will bite

- **`Prng` is xorshift32 and must stay 32-bit.** Any 32×32 multiply silently
  loses precision in JavaScript past 2^53 and would break web/native puzzle
  identity. `dart:math`'s `Random(seed)` is not stable across Dart versions —
  do not use it in a generator.
- **`generatorVersion` and the manifest ship together.** Bumping one without
  rebuilding the other makes the loader refuse to start the game, by design.
- **Windows accessibility bridge.** `MaterialApp.builder` wraps the whole app in
  `ExcludeSemantics` on Windows only. Removing it makes release builds
  access-violate in `flutter_windows.dll` seconds after launch. It must wrap the
  builder, not the home screen — dialogs and sheets live in the overlay above it.
- **`rootBundle` in widget tests.** Asset loads through the test binding never
  complete after the first `testWidgets` case, so `test/ui_test.dart` reads the
  manifest off disk once in `setUp` instead. The app itself uses `rootBundle`
  normally.
- **Stale `flutter_tester` processes** hold `build\native_assets\windows\sqlite3.dll`
  and make `flutter test` crash with an access-denied deletion error. Kill them.
- **A seed is only meaningful with the tier it was generated for.**
  `generate(tier, seed)` salts the PRNG with the tier and picks that tier's
  parameters, so the same seed under another tier is a different puzzle. The
  manifest builder originally re-filed a seed into whichever tier its measured
  difficulty suggested, which stored a rating belonging to a puzzle that no
  longer existed once the level was replayed. `--verify` caught it. Candidates
  are now kept only for the tier that produced them; the band check rejects the
  rest. Do not "optimise" that back.
- **Sudoku difficulty is not clue count.** A 24-clue grid is usually still a
  hidden-singles exercise. The harder tiers dig several times from one seed and
  keep whichever attempt the solver found hardest — that, not clue count, is
  what makes Expert need locked candidates, hidden pairs, triples and X-wings.

## Phone layout (learned on a real A42, 360dp wide)

Three things looked fine on desktop and were wrong on a handset. All were
invisible to the widget tests, which run at a desktop size.

- The home grid's `childAspectRatio` now depends on the column count. At one
  column the desktop ratio made each tile over 200dp tall and a phone showed
  three games.
- The Sudoku number pad computes its height instead of hard-coding 116, and sits
  in a `SafeArea`. The bottom row of keys was clipped by the gesture bar.
- `PlayScreen` drops the game name from the title below 480dp, and moves Pause
  into the overflow. With a timer plus the module's own actions, the title had
  about 45dp and rendered as "Easy…" — hiding the only part that says which
  level you are on.

If you touch any of these, check on a phone, not just the tests.

## Jigsaw's picture chooser (Android)

`image_picker`'s gallery path is deliberately NOT used on Android. It fires
ACTION_GET_CONTENT with no chooser, so Android hands it to the default handler —
on a Samsung A42 that is the Files browser, and there is no way to reach a
gallery at all. `MainActivity.kt` adds a `puzzle_app/pick_image` method channel
that wraps the intent in `Intent.createChooser`, so the row of apps appears and
the player picks Gallery, Photos or Files.

Two things had to be true before that worked, and both are easy to undo by
accident:

- The chooser is based on **ACTION_PICK**, not ACTION_GET_CONTENT. Gallery apps
  register for PICK; file browsers register for GET_CONTENT. GET_CONTENT rides
  along in `EXTRA_INITIAL_INTENTS` so Files stays available as one icon among
  several rather than the only destination.
- `AndroidManifest.xml` needs `<queries>` entries for both actions. Since
  Android 11 an app only sees other apps it declares, and a chooser with one
  visible target skips the chooser and launches it directly. Without the
  queries block the chooser looked broken when the real problem was visibility.

Neither action needs a storage permission — the chosen app returns a single URI
with read access granted — so the no-permissions promise is intact. Verified
after the change: the release APK still declares no INTERNET.

## Offline enforcement (§1)

- Android: the main manifest declares `tools:node="remove"` for `INTERNET` and
  `ACCESS_NETWORK_STATE`, so no dependency can merge network permission into a
  release build. Debug/profile keep INTERNET for hot reload only.
- macOS: `Release.entitlements` has no network entitlement.
- Web: `web/flutter_bootstrap.js` pins `canvasKitBaseUrl` and, less obviously,
  `fontFallbackBaseUrl` — the engine otherwise downloads Noto fallback fonts
  from `fonts.gstatic.com` at runtime for any glyph the bundled font lacks.
  Verified behaviourally: a release build served locally made **9 requests, all
  same-origin**. Note the gstatic strings still appear in `main.dart.js` and
  `flutter.js` as dead defaults — grepping the bundle is not the test, running
  it is.
- No analytics, no crash reporting, no remote config, anywhere.

## Open items still owed to the spec (§14)

- Type family (must be self-hostable, with tabular figures). `Type.family` is
  `null` — one line to change once chosen. Until then a missing glyph renders
  as tofu on web rather than fetching a fallback, which is the correct trade.
- App name and icon.
- Cryptogram vs Codeword: one module or two.
- Web gameplay is **unverified interactively** — the app boots, the drift WASM
  database initialises, and nothing goes off-origin, but nobody has played a
  puzzle in a browser yet.
- Jigsaw's drag surface now has widget tests (`test/jigsaw_ui_test.dart`), but
  **image import still needs a real device** — `image_picker` and the EXIF /
  downscale / thumbnail pipeline have never run against a real photo.
- Jigsaw still clips the source image per piece per frame. Outlines are cached
  now, but §8's suggestion of caching each piece as a *texture* has not been
  done. 400+ pieces on a mid-range phone is the case to measure before assuming
  it is fine.
- **Android is verified**: built, installed and played on a Samsung A42
  (SM-A426U, Android 13, arm64). The release APK declares **no INTERNET
  permission** — confirmed with `aapt2 dump permissions`, which is the first
  hard proof of §1 on a shipping artifact, and it matters because `image_picker`
  could have merged one in. iOS has still never been built.
- **Jigsaw image import is verified on the phone**: chooser → Samsung Gallery →
  tap a photo → returns to the app with the picture imported and previewed.
  The EXIF/downscale/thumbnail pipeline ran against a real photo.
- One Windows smoke-run exited with code 0 inside 20s where it normally stays
  up; three immediate re-runs were all fine and the exit code was clean rather
  than the `0xC0000005` access-violation signature. Unexplained, not reproduced.

Closed since v0.2 was written:

- Manifest search cost: 240 verified Sudoku seeds build in ~6s. Not a concern.
- Desktop keyboard grid navigation: built into the Sudoku board (arrows move
  and wrap, digits enter, backspace clears, space toggles pencil mode).
- Web build: runs, with drift's WASM assets vendored into `web/`.
