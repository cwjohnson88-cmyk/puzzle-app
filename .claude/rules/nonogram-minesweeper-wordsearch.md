# Nonogram, Minesweeper, Word Search, Cryptogram — rules

Pull this before touching those boards.

---

## Nonogram

**Had the Sudoku bug, fixed 2026-08-08.** The shell counted a filled square that is not in the
picture as a mistake, and the board drew it exactly like a correct one — `_GridCell` was never
even passed the solution. It matters *more* here than in Sudoku: a nonogram is read line by
line off what is already on the grid, so one wrong square is not an isolated error, it is a
false premise under every deduction that follows, with nothing to point at. Wrong fills render
in the error colour now.

- Nonogram already dims a row or column's clues once that line is complete
  (`isRowComplete` / `isColComplete`, behind a setting). **Check before building it again.**
- **Painting is driven by a `Listener` on the whole grid**, not per-cell pan recognisers — see
  `input-and-layout.md`. Scroll physics are suppressed while a paint is in progress.
- Cell size was capped at 34dp, so a 5×5 sat small in the middle of an empty phone screen. The
  cap is **56** now; large grids never reach it.
- **Expert is 20×20**, which came out at 13dp squares. The floor is **26dp** and it scrolls.
- Clue numbers use a **narrower unit than a grid square** (0.72 of one). The widest 20×20 row
  clue is eight numbers, which at a full cell was 208dp of a 375dp screen — over half the phone
  spent on gutter. The numbers are sized off that unit rather than off the cell, so a clue can
  never overflow its own slot. Sizing them off the cell and guessing the ratio overflowed the
  stacked column clues **twice**, at 0.62 and again at 0.72.
- **Still open:** on a phone a 20×20 nonogram is mostly gutter whatever you do. The real answer
  is a **sticky clue gutter** that stays put while the grid scrolls under it. Not built — it
  would sit on top of the `Listener`-based painting path, which is delicate.

---

## Minesweeper

**Plays by the original rules:**

- **Opens fully closed.** `MinesweeperState.fresh` does not pre-reveal. The guaranteed opening
  still exists and is still what the no-guess proof rests on — it is spent on the player's
  first tap instead, wherever that lands (`beginAt`), and the first tap can never detonate.
  That keeps the verified puzzle intact while starting the way Minesweeper always has.
- **One mine ends the game.** It used to cost a star and carry on, which took the tension out
  of every tap. The field shows every mine, an overlay says so, Try again restarts. `lost` is
  serialized.
- **A lost game replaces the board, it does not cover it.** The first cut was a translucent
  sheet over the field, which reads as "you can still play this" — you cannot. The field goes;
  a large mine and Try again are all that is left.
- **Mines are drawn, not borrowed.** Material has no bomb; the board used to put a plain filled
  circle there, which reads as a counter. `_MinePainter` draws body, spikes and a glint.

**Contrast:** dug and undug cells differed by **9 in 255** — under four percent, for the one
distinction the entire game is played on. Undug ground is a solid tone with a light top-left
and dark bottom-right edge now, so the frontier reads at a glance. Measured at 35/255 after.

**Expert is 30×16.** Fitted to a phone that gave 11dp cells, clamped up to a 14dp floor — a
third of a fingertip, on the one game where a mis-tap detonates a mine. The floor is a **touch
target now (34dp)** and big boards scroll. The board was always inside scroll views; it just
shrank itself out of usability before they could do anything.

Plain tap input. Counts and shows mistakes.

---

## Word Search

- **The trace is anchored with a raw `Listener`, not a pan recogniser.** See
  `input-and-layout.md` — this one dropped the first letter of every word.
- **Found words are ringed**, not washed. The ring is a `foregroundDecoration` on the grid, so
  it draws over the letters without another layer, and it follows the word's direction —
  diagonals get a slanted capsule, as on paper.
- Word lists must be readable inside a widget test's fake-async zone — see `testing.md` and
  `WordSearchModule.debugAssetReader`.
- Counts **no** mistakes: a wrong trace simply does not match.
- Its hint is the documented exception to the "hints finish the puzzle" contract — it reveals a
  word's first letter, never the word, so it can only point.

---

## Cryptogram

- Letter tiles are `HitTestBehavior.opaque` — see `input-and-layout.md`.
- A letter is selected when the board opens, or the first keypress is silently discarded.
- Counts **no** mistakes: marking cryptogram letters would give the puzzle away.
- Erase uses `Icons.backspace_outlined`, never the '⌫' character — see `visual.md`.
