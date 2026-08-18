# Puzzle App — working notes

Flutter implementation of *Puzzle App — Shared Shell Specification v0.2*. Section refs
(§3, §13, …) point at that spec.

Seven games — Sudoku, Word Search, Nonogram, Kakuro, Minesweeper, Cryptogram, Jigsaw.
All in, all refined, **1,020 shipped levels** verified by the CI gate. Analyzer clean.
Windows + web release builds run; Android built, installed and played on a real Samsung A42.
iOS has never been built.

Product constraints, non-negotiable: **no ads, completely free, fully offline (zero network
calls, no network permission), no sign-in, airplane-safe.**

## Where things live

- **Source: `C:\Users\cwjoh\Claude\puzzle-app`** — *not* on E:. E: is exFAT, which has no
  reparse-point support, so Flutter's plugin symlinks fail there with
  `ERROR_INVALID_FUNCTION` and desktop builds cannot link. Verified, not assumed.
- **Builds/deliverables: `E:\Puzzle App\_build\`** — per the standing rule.
- Runtime DB: application-support dir, **not** Documents (which is drift's default).

## Commands

```bash
flutter test
```

```bash
dart run tool/build_manifests.dart --verify
```

```bash
flutter test --update-goldens test/golden_capture_test.dart
```

```bash
flutter build apk --release --target-platform android-arm64
```

```bash
flutter build web --release --no-web-resources-cdn
```

`--verify` re-generates and re-validates every shipped seed — **run it on any generator or
solver change.** `--no-web-resources-cdn` is not optional: without it the web build fetches
CanvasKit from gstatic at runtime, breaking §1.

## ⛔ Always-live rules

Tripwires. Each exists because something broke. The reasoning is in the rules file named
beside it — **pull that file before working in the area.**

| Rule | Detail in |
|---|---|
| **Never use a pan recogniser for board input.** Raw `Listener` only. Shipped broken twice. | `input-and-layout.md` |
| **Red means WRONG only.** Never re-add `\|\| conflicts.contains(index)` to the Sudoku cell text colour. | `sudoku.md` |
| **If the shell counts a mistake, the board must show it.** Wrong twice — Sudoku, then Nonogram. | `visual.md` |
| **Colours come from `PuzzleTokens` only.** Never hardcode a `Color` in a widget. | `visual.md` |
| **A hand-built `TextStyle` carries no font family.** Bitten twice. Set the face explicitly. | `visual.md` |
| **A free-play (Jigsaw) finished session must be DELETED** — deletion is the only way "done" is represented; leaving the row lingers the puzzle and reopens it broken. | `architecture.md` |
| **The play clock stops on background.** A lifecycle hook that only flushes leaves the `Stopwatch` running and inflates elapsed. | `architecture.md` |
| **Undo must restore every cell a move changed** (Sudoku auto-remove touches ~20 peers). One move carries all of them. | `sudoku.md` |
| **Portrait only.** Every board overflows in landscape; the lock is in `main.dart`. | `input-and-layout.md` |
| **Never use '⌫' or any bare character as an icon** — this app ships no font fallback, so it renders as nothing. | `visual.md` |
| **Never remove the Windows `ExcludeSemantics` wrapper** in `app.dart`. Release builds access-violate without it. | `android-and-offline.md` |
| **Never run two `flutter test` invocations at once** — they fight over `sqlite3.dll`. Serialise, including across sub-agents. | `testing.md` |
| **A seed is only meaningful paired with its tier.** Never re-file seeds across tiers. | `generation.md` |
| **`generatorVersion` and the manifest ship together.** | `generation.md` |
| **`Prng` is xorshift32 and must stay 32-bit.** Never use `dart:math`'s `Random(seed)` in a generator. | `generation.md` |
| **Difficulty bands are measured, not guessed.** Run the `tool/calibrate_*` first — guessed wrong three times. | `generation.md` |
| **Nothing in `games/` may import another game** (§2). The registry is the seam. | `architecture.md` |
| **Zero network calls, zero new dependencies** without saying so explicitly. | `android-and-offline.md` |
| **Check layout on a phone and on the hardest tier** — the widget tests run desktop-sized, and everything was only ever checked on the easiest level until it wasn't. | `input-and-layout.md` |

## Rules index — pull what you are touching

| File | Pull it when |
|---|---|
| `.claude/rules/sudoku.md` | touching `lib/games/sudoku/**` |
| `.claude/rules/jigsaw.md` | touching `lib/games/jigsaw/**` — the deepest geometry here |
| `.claude/rules/kakuro.md` | touching `lib/games/kakuro/**` |
| `.claude/rules/nonogram-minesweeper-wordsearch.md` | touching Nonogram, Minesweeper, Word Search or Cryptogram |
| `.claude/rules/input-and-layout.md` | gesture handling, hit-testing, touch targets, any layout |
| `.claude/rules/generation.md` | any generator, solver, or `tool/build_manifests.dart` |
| `.claude/rules/testing.md` | writing tests, using the capture rig, or the suite is behaving strangely |
| `.claude/rules/android-and-offline.md` | platform code, permissions, pubspec, fonts, anything near the network |
| `.claude/rules/visual.md` | theme, chrome, celebration, typography, contrast |
| `.claude/rules/architecture.md` | adding a game, `GameModule` surface, settings, module seams |
| `.claude/rules/open-items.md` | picking the next piece of work |

## Working style here

**Look at the artifact.** `flutter test --update-goldens test/golden_capture_test.dart` renders
every game at phone size in both themes. Every defect in the Kakuro/Minesweeper/Nonogram round
was invisible to 280 passing tests and obvious in one glance at a capture.

**Drive the real widgets.** Unit tests on logic caught none of the five defects that surfaced
the moment widget tests drove the actual UI.

**Review cold,** in a fresh context — `/review-cold`. An agent reviewing its own work at the
end of a long session is the most tired reader in the room.

**Verify claims against artifacts.** Run the test, open the screenshot. A report that something
works is not evidence that it works.

## RTK — use it for these, never for Flutter

`rtk` (`~/.local/bin/rtk.exe`) compresses verbose command output. **Measured on this repo**,
not taken on faith:

| Prefix with `rtk` | Measured |
|---|---|
| `rtk git log`, `git diff`, `git show` | 10.8 KB → 1.2 KB (**89%**) |
| `rtk ls`, `rtk find`, `rtk tree` | 8.0 KB → 2.3 KB (**71%**) |
| `rtk grep` / `rtk rg` | groups by file, strips whitespace |

### ⛔ Never `rtk test` a Flutter command

`rtk test flutter test …` compressed 88% and **threw away the failure reason** — it reports
which test failed but not the expectation, the actual value, or the `reason:` string. RTK has
no Flutter or Dart handler; its generic test wrapper does not understand Flutter's format.
Run `flutter test`, `flutter analyze` and `dart run` **bare**.

(RTK's own instructions claim prefixing is "always safe". On this project that is false, which
is why it is not installed globally and why its 141-line instruction block was not kept.)

### Do not bother on already-small output

`rtk git status` went 55 → 115 bytes: the header costs more than it saves. Use it where output
is genuinely verbose, which is the only place it pays.
