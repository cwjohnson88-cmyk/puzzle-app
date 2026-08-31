# Puzzles

A nine-game offline puzzle suite built in Flutter. One shared shell, nine
independent games, and a strict product promise:

> **No ads. Completely free. Fully offline — zero network calls, no network
> permission, airplane-safe. No sign-in, no accounts, no tracking.**
>
> Personal **creator** builds leave every level and computer-opponent rung
> open (`OWNER_UNLOCK` defaults on). Store builds must pass
> `--dart-define=OWNER_UNLOCK=false` so the play-to-unlock ladder applies.

Everything runs on-device. There is no analytics, no crash reporting, and no
remote config anywhere in the app — the release build declares no `INTERNET`
permission, which is verified against the shipping APK.

## The games

| Game | Structure | What makes a level valid |
|---|---|---|
| **Sudoku** | 4 tiers × 60 | unique solution, solvable with no guessing (technique ladder) |
| **Word Search** | 4 tiers × 50 | each word placed once, no blocklisted word left in the grid |
| **Nonogram** | 4 tiers × 40 | line-solvable to completion, therefore unique |
| **Kakuro** | 3 tiers × 40 | propagation-complete **and** exactly one solution |
| **Minesweeper** | 3 tiers × 40 | no-guess from the guaranteed opening |
| **Cryptogram** | 3 tiers × 60 | original texts only; cipher is a round-tripping derangement |
| **Jigsaw** | free play | import a photo, choose a piece count; interlocking cut |
| **Connect Four** | free play | two players or a computer ladder; four in a row wins |
| **Othello** | free play | two players or a computer ladder; outflank to flip, most discs wins |

The seven ladder games ship **1,020 verified levels in total.** They are not
generated on the device —
every seed is produced offline and verified before it ships (see *Generation*
below), which is what makes the "every puzzle has exactly one solution,
reachable by reasoning" guarantee real.

## Platforms

- **Android** — built, installed, and played on real hardware (Samsung A42).
- **Windows** and **Web** — release builds run.
- **iOS / macOS** — not built yet.

Difficulty progresses through tiers; the shell owns level select, progress,
hints, the completion celebration, and a per-game "How to play" manual.

## Architecture

Each game is split in two:

- **`lib/games/<game>/<game>_generator.dart`** — pure Dart, *no Flutter
  imports*, so the offline build tool can run it. Holds the generator **and**
  the solver (the solver also powers in-game hints).
- **`lib/games/<game>/<game>_module.dart`** — the Flutter module: owns the
  widgets, delegates generation to the generator, and talks to the shell only
  through a narrow `ShellAccess` interface.

Two rules keep it honest:

- **Nothing in `games/` imports another game.** The registry is the only seam.
- **Level seeds come from build-time-verified manifests** in
  `assets/manifests/`, never from on-device generation.

### Project layout

```
lib/
  games/<game>/      generator + solver + module, one folder per game
  shell/             registry, persistence (Drift), progression, scoring,
                     session, theme, and all shared UI
  main.dart
tool/                build_manifests.dart and per-game calibrators
assets/manifests/    the verified level seeds
test/                widget + logic tests, and the golden capture rig
```

Persistence is [Drift](https://drift.simonbinder.eu/) (SQLite). The bundled
type family is **PuzzleSans** (a renamed build of Montserrat, under the OFL —
`assets/fonts/OFL.txt`); shipping the font is part of the offline promise, since
a font the engine has to fetch would be a network call.

## Build & test

```bash
flutter test
```

```bash
flutter analyze
```

Re-generate and re-validate every shipped level (run this on any change to a
generator or solver — it fails if a manifest no longer matches its generator):

```bash
dart run tool/build_manifests.dart --verify
```

Release builds:

```bash
flutter build apk --release --target-platform android-arm64
```

```bash
flutter build web --release --no-web-resources-cdn
```

> `--no-web-resources-cdn` is **not optional** on web: without it the build
> fetches CanvasKit from a CDN at runtime, which would break the offline rule.

### Golden capture rig

`test/golden_capture_test.dart` renders every game at phone size in both light
and dark themes. It doubles as a visual-regression check and a way to *look at*
each board:

```bash
flutter test --update-goldens test/golden_capture_test.dart
```

## Contributor notes

Design decisions, hard-won gotchas, and per-area tripwires live in
[`CLAUDE.md`](CLAUDE.md) and the `.claude/rules/` files. Pull the relevant rules
file before working in an area — most rules exist because something broke once.
