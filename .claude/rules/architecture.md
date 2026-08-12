# Architecture — rules

Pull this when adding a game, or changing how modules talk to each other.

## The spine

Each game splits into a **pure-Dart generator + solver** (no Flutter imports, so the offline
build tool can run it) and a Flutter module wrapping it.

Level seeds are **not** derived on device — they come from build-time-verified manifests in
`assets/manifests/`, which is what makes the "every puzzle has exactly one solution" guarantee
real.

## ⛔ Nothing in `games/` may import another game

That is §2. **The registry is the seam.** Modules reach the shell only through `ShellAccess`,
never the database directly.

## Adding a game

1. `lib/games/<game>/<game>_generator.dart` — **pure Dart, no Flutter imports.** Extends
   `PuzzleGenerator`: `generate`, `validate`, `tiers`, `par`, `difficultyBandFor`. This is what
   the build tool runs, and it holds the solver that §9's runtime hints also need.
2. `lib/games/<game>/<game>_module.dart` — extends `LadderModule` (or `FreePlayModule`),
   delegates generation to the generator, owns the widgets.
3. Register it in `lib/shell/registry/registry.dart` **and** in `generators` in
   `tool/build_manifests.dart`.
4. `dart run tool/build_manifests.dart` and commit the manifest.

## Prefer deep modules

A module with a small interface and real functionality behind it is easy to test — you wrap one
boundary and catch a lot. Many small modules with tangled dependencies are hard to test, hard
for an agent to navigate, and push you toward mock-heavy tests that assert the implementation
is what it is.

**Feedback loops are the ceiling on how well anything — human or agent — can work in this
codebase.** When output is consistently poor here, suspect the loop before the prompt.

## What a `GameModule` owes the shell

- `isSolved(session)` — every installed game answers from its own state. Added because boards
  call `markComplete` from their own input paths, so a hint filling the last square never
  finished the level. `HintService.use` checks it after applying.
- `objective`, `howToPlay`, `tips` — rendered by `showHowToPlay`. Write them for somebody who
  has never seen the game, and write them about **this app** rather than the generic game:
  whether a wrong answer is marked, what a long press does, what ends the run. Reachable from
  **two** places, because a newcomer and a stuck player are in different spots — the help icon
  on level select, and How to play in the board's three-dot menu.
- `showsTimer` — also governs pause. A module that declines the clock has nothing to pause, so
  the pause button and the three-dot overflow both disappear.

## Settings are reachable from inside a game

Via the three-dot menu: theme (Auto/Light/Dark) plus that game's own options, in a sheet over
the board. Deciding the screen is too bright happens mid-puzzle, and leaving a level to fix it
costs the player the thing they were doing. `GameSettingTile` is shared with the settings
screen so both render the same.

⚠️ This put the three-dot menu **back** on Jigsaw, which had been asked to lose it. It was
removed when the only thing in it was Pause for a clock Jigsaw does not run; it carries
Settings now. `test/play_chrome_test.dart` states that.

## Runtime database

Application-support dir (`%APPDATA%\com.puzzleapp\puzzle_app` on Windows), **not** Documents,
which is drift's default.

## Dead fixtures

`lib/games/notejar/` and `lib/games/tapcount/` are **not installed** — Sudoku and Jigsaw
replaced them, as §12 requires. They remain purely as the fixture `test/db_test.dart` drives
the shell against. They have no manifest and never appear on the home screen.
