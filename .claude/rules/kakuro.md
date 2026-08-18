# Kakuro — rules

Pull this before touching `lib/games/kakuro/**`.

## ⛔ Kakuro shipped with no clue numbers at all

`_CluePainter` was drawing into a canvas **48 × 0**.

A `CustomPaint` with no child and no explicit size collapses to zero in any axis whose
constraints are loose, and `Row` hands its children loose cross-axis constraints unless told
otherwise. Fix: `crossAxisAlignment: CrossAxisAlignment.stretch` on the grid rows.

Nothing failed and nothing threw — the cells were still there and still tappable, just blank.
A Kakuro without its sums is not a puzzle. **If you ever build a grid of `CustomPaint` cells
again, print the painter's `size` before believing it.**

The clue sums also drew in the platform's default face, because a `TextStyle` built inside a
painter inherits nothing from the theme. They set `Type.family` now, which also restores the
tabular figures that keep two-digit sums aligned.

## Grid layout — `latticeLayout`, not random walls

Kakuro grids were **13% playable**: an Easy 7×7 averaged **6.4** white cells, in two
disconnected scraps.

The uniqueness tuning (runs of at most three) was sound and is unchanged — the *layout* was the
problem. Walls were scattered at random and then pruned, because every white cell needs a run
of two in BOTH directions, and that prune cascades: walling one cell orphans the next.

`latticeLayout` puts the walls on a diagonal of period `maxRun + 1`, which gives runs of three
both ways by construction, so almost nothing is pruned. Measured with `tool/sweep_kakuro.dart`
(n=3000): **41/50/53% playable**, 20/40/65 white cells, at the same uniqueness rate.

- Longer runs still do not work — **no unique 9×9 at all** with runs of four or five.
- Bigger grids need proportionally more tries: 8.7% of fills are unique on a 7×7, **0.2% on an
  11×11**. That is what `attempts` per tier is for.
- The underlying fragility is unchanged and is in `generation.md`: random fills give runs with
  middling sums and therefore many solutions. Short runs plus a per-row/column low/high digit
  bias are what pin it down. **Do not "simplify" those.**

## `candidatesFor` computes the mask for THIS cell, so it skips the target

`KakuroModule.candidatesFor(s, cell)` must treat `cell` as the blank being solved for and never
fold its current value into `used`/`remaining`. It used to iterate the whole run without
excluding the target, so **selecting a cell that already held a digit computed the mask for the
run's other blank** — it counted the selected cell's own value as fixed and greyed out every
digit that could replace it, exactly when a player was trying to fix a wrong entry. The mask for
a cell must not depend on what is currently in it. `test/kakuro_test.dart` asserts that invariant
(mask when empty == mask when filled). The mask is advisory only — the pad does not block a
dimmed digit — but an advisory that lies is still a defect.

## Input

Plain tap, no drag, no coordinate mapping — which is why Kakuro never had the gesture bugs the
other boards did. Keep it that way.

The running-totals row is **reserved whenever totals are on** (a blank placeholder line when no
cell is selected), so the first tap does not grow the pad and jump the vertically-centred grid up
under the finger.

Clue sums are drawn in `textPrimary` on the `clueWall` token (darker than the wall in dark theme),
measured 5.35:1 light / 7.44:1 dark — the sums are the puzzle, so their contrast is not optional.

The whole app is **portrait-locked** (`main.dart`) — the board sizes off the shorter edge and
stacks the pad beneath it in a plain Column, which overflows the keypad off-screen in landscape.
Do not assume a landscape layout exists.

Kakuro has an erase button in the action bar next to the pencil, for the same reason Sudoku
does: the pad's ⌫ is the last key of many and players do not find it.

Kakuro **counts and shows** mistakes. See the cross-cutting rule in `visual.md`.
