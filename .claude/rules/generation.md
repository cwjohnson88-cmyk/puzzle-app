# Generators, seeds and calibration — rules

Pull this before touching any `*_generator.dart`, any solver, or `tool/build_manifests.dart`.

## ⛔ A seed is only meaningful paired with its tier

`generate(tier, seed)` salts the PRNG with the tier and picks that tier's parameters, so the
same seed under another tier is a different puzzle.

The manifest builder originally re-filed a seed into whichever tier its measured difficulty
suggested, which stored a rating belonging to a puzzle that no longer existed once the level
was replayed. `--verify` caught it as a live bug. Candidates are now kept only for the tier
that produced them and the band check rejects the rest. **Do not "optimise" that back.**

## ⛔ `Prng` is xorshift32 and must stay 32-bit

Any 32×32 multiply silently loses precision in JavaScript past 2^53 and would break web/native
puzzle identity. `dart:math`'s `Random(seed)` is **not stable across Dart versions** — never
use it in a generator.

## ⛔ `generatorVersion` and the manifest ship together

Bumping one without rebuilding the other makes the loader refuse to start the game, by design.

## Difficulty bands are measured, not guessed

There is a `tool/calibrate_*` per game that prints the real distribution, and the bands come
from it. These were got wrong by guessing three separate times (Sudoku, Nonogram, Cryptogram).
**Always calibrate first.**

For Nonogram / Kakuro / Minesweeper, tier is board size, so the difficulty band is a
consistency assertion rather than a measurement. The real gate there is solvability without
guessing.

## ⚠️ Kakuro generation is fragile and hard-won

Random fills give runs with middling sums and therefore many solutions — measured, **59 of 60
grids had five or more**. Only short runs (2–3 cells) plus a per-row/column low/high digit bias
make it pin down. **Do not "simplify" those settings.**

## Per-game notes

- **Word Search** — the filler is re-rolled up to 40 times to avoid accidentally spelling a
  blocklisted word. Without that, four in five Expert grids were thrown away.
- **Cryptogram** — 212 original texts, no quotations, so no attribution or licence question.
  Tiers are length terciles, assigned by the corpus builder so they stay balanced however the
  lines were written.
- **Minesweeper** — no-guess from the opening, which opens a zero region.

## Verification gate

`dart run tool/build_manifests.dart --verify` re-generates and re-validates every shipped seed
and exits non-zero if a manifest no longer matches its generator. **Run it on every change to
a generator or solver.** It has already caught one real bug.

Manifest search cost is not a concern: 240 verified Sudoku seeds build in ~6s.

| Game | Tiers × levels | Verified by |
|---|---|---|
| Sudoku | 4 × 60 | unique solution + no guessing (technique ladder) |
| Word Search | 4 × 50 | each word placed once, no blocked word in the grid |
| Nonogram | 4 × 40 | line-solvable to completion, so unique |
| Kakuro | 3 × 40 | propagation-complete **and** exhaustive count == 1 |
| Minesweeper | 3 × 40 | no-guess from the opening |
| Cryptogram | 3 × 60 | corpus meets §13; cipher is a round-tripping derangement |
| Jigsaw | free play | geometry, snapping and persistence unit-tested |
