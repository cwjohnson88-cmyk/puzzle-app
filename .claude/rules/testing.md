# Testing and the capture rig — rules

Pull this before writing tests, or when the suite behaves strangely.

## The golden capture rig

`test/golden_capture_test.dart` is **not an assertion suite** — it is the screenshot rig that
produces the "current build" half of any visual comparison. 12 captures (6 scenes × light/dark)
at 375×812 logical, DPR 2, headless.

```bash
flutter test --update-goldens test/golden_capture_test.dart
```

Two things had to be solved for it to be worth anything, and both are easy to undo:

- **Real fonts, or the capture is worthless.** `flutter test` ships a font that draws every
  glyph as a filled box, so an unprepared golden is black bars where the words are and empty
  squares where the icons are — fine for diffing, useless for judging how something looks.
  `loadRealFonts()` pulls Roboto and MaterialIcons from
  `$FLUTTER_ROOT/bin/cache/artifacts/material_fonts/`.
- **The play clock must be pinned.** `GameController.debugElapsedOverride` is `null` in
  production and pinned by the rig. Without it a golden records *how busy the machine was* —
  the completion captures passed in isolation and failed under full-suite load, because the rig
  taps out all 81 cells and that takes ~2s alone and ~4s under parallel load. Do not remove
  the pin.

## Driving the real input path

Writing straight into `values` never trips the controller tick that `GameScaffold` watches, so
the completion flow simply never runs and the celebration never appears. Completion captures
must tap cell → pad digit for all 81 cells.

## Things that will bite

- **Stale `flutter_tester` processes** hold `build\native_assets\windows\sqlite3.dll` and make
  `flutter test` crash with an access-denied deletion error. Kill them.
  **Corollary: never run two `flutter test` invocations concurrently** — including from
  parallel sub-agents. Serialise it.
- **`rootBundle` in widget tests** — asset loads through the test binding never complete after
  the first `testWidgets` case, so `test/ui_test.dart` reads the manifest off disk once in
  `setUp` instead. The app itself uses `rootBundle` normally.

## ⭐ Look at the PNGs

They are the artifact; the test asserting they match is secondary. **Every defect in the
Kakuro / Minesweeper / Nonogram round was invisible to 280 passing tests and obvious in one
glance at a capture** — a clue painter rendering into a zero-height canvas, a 13%-playable
grid, a 4%-contrast frontier.

Fresh boards are not enough:

- Capture **mid-play** too. A fresh grid hides found-word highlighting, crosses, flags and
  wrong entries — which is most of what a board actually looks like while it is being played.
- Capture the **hardest tier** (`hardest_<game>.png`), built straight through `LevelLauncher`
  because those tiers are locked. Everything had only ever been looked at on level 1 of the
  easiest tier — the smallest board each game owns — and **layout breaks at the other end.**

## Two things the rig needs

Both cost an afternoon to work out:

- **A widget test runs in a fake-async zone, so real file I/O never completes inside one.**
  That is the real reason behind the `rootBundle` note above. Anything the app loads from
  assets has to be read synchronously up front and served from memory — the manifests already
  were, and Word Search's word lists now are, via `WordSearchModule.debugAssetReader`. Without
  it the Word Search capture sat on the level select forever and looked like a locked level.
- **Captures assert `find.byType(PlayScreen)` before shooting.** A capture that never reached
  the board is worse than no capture: it looks like a screenshot of a design decision.

## Contracts worth knowing

- **`test/hints_test.dart`** states the hint contract against every ladder game: a hint returns
  something with a description; **every hint changes the board** (compared by serializing
  before and after — a hint that returns a cheerful message and does nothing looks like success
  to any loop watching only the return value); no hint ever puts something WRONG on the board;
  asking repeatedly **finishes the puzzle**. Word Search is the documented exception.
  - The bug it found: **a hint that filled the last square did not finish the level.** Boards
    call `markComplete` from their own input paths and a hint does not go through one, so a
    player spending their last hint on the last cell got a solved board, no celebration, no
    stars, no progression. `GameModule.isSolved(session)` exists now and `HintService.use`
    checks it after applying.
  - Hints are **off by default** (§9), so the service returns null until the player opts in.
    The test states that rather than working around it.
- **`test/how_to_play_test.dart`** requires every installed game to have an objective and at
  least three steps, insists each line reads as a sentence, and rejects words the app invented
  for itself (tier, seed, module, generator, widget). **A game that ships without rules fails
  the suite.**
- **`test/play_chrome_test.dart`** pins which chrome each module gets from `showsTimer`.
- **`test/jigsaw_test.dart`** pins the exposed setting keys so a removed toggle cannot creep back.
- **`test/round_trip_test.dart`** drives a *played* board (six hints deep) through
  serialize→reload→serialize and through the real drift database for every ladder game, guarded
  against a vacuous pass. It also pins the one-session-per-exclusive-game invariant: `saveSession`
  resolves conflicts on the primary key, not the `concurrency_key` unique index, so the invariant
  is held solely by `LevelLauncher.launch` deleting the old row — remove that loop and every
  autosave on a newly opened level throws `UNIQUE constraint failed`.
- **`test/free_play_completion_test.dart`** — a finished free-play session's row is deleted, and
  `disposeSessionResources` releases its files. (The widget half asserts the row only; the board's
  image loader holds a Windows file handle that makes a delete inside a live widget test flaky —
  a test-environment artefact, so file cleanup is asserted without a widget.)
- **`test/game_controller_clock_test.dart`** — the clock freezes on background and a manual pause
  survives a background/foreground cycle. Uses small real-time delays (it drives a real
  `Stopwatch`).

## Test quality

Unit tests on logic caught **none** of the five real defects found when widget tests first
drove the actual UI. Five of seven games had one. Kakuro and Minesweeper did not — they are
plain tap input, which is exactly where the others broke.

Drive the real widgets. A test that pokes state directly is testing your own mental model.
