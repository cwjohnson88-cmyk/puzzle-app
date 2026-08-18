# Sudoku — rules

Pull this before touching `lib/games/sudoku/**`.

## ⛔ Red means WRONG, and nothing else

Do **not** put `|| conflicts.contains(index)` back into the cell text colour.

A player put a digit in the only square it could go and the board called it wrong. The
puzzles were not at fault — an independent audit (`test/sudoku_integrity_test.dart`, which
deliberately shares no code with `SudokuSolver`) confirms all 240 shipped levels are legal,
uniquely solvable, and never conflict under perfect play. The lie was in the marking.

`_Cell` reddened any cell in `conflicts()`, i.e. any duplicate — but **two correct digits can
never duplicate each other**, so a correct digit only ever clashes with a WRONG one. Every
cell the duplicate check reddened on its own was innocent. Confirmed on the player's own
board: a correct 1 at r4c7 shared row 4 with two wrong 1s and was painted red alongside them.

The duplicate wash now only lands on a cell that is itself wrong.
`test/sudoku_marking_test.dart` locks this down.

## Wrong entries must be visible

Wrong entries are shown in the error colour. A wrong digit usually does not duplicate
anything in its row, column or box, so before this the duplicate highlight left most mistakes
looking identical to correct answers — while still silently costing the player a star.
**If the shell counts it, the board has to show it.**

That defect compounds: a wrong digit left on the board poisons every deduction after it. It
is reachable in one move on Easy level 0 — a single wrong entry can leave a unit where the
only cells that *look* able to take a 1 are all cells whose true value is not 1. Hence the
erase button.

## The number pad counts against the SOLUTION, not the board

Counting placements meant a single wrong copy could take a digit's tally to nine and grey its
key out while a real home for it was still empty, locking the player out for a reason nothing
explained.

**A digit with all nine placed leaves the pad entirely** rather than greying out. Its slot
stays as an empty placeholder, keyed per digit: the keys must not shuffle under a thumb, and
nine finished digits sharing one placeholder key crashed the lazy grid outright
(`'insertFirst || _childElements[index - 1] != null': is not true`).

## Undo and erase

- Undo (button + ctrl/cmd+Z, 200 moves) restores the board but **never refunds a mistake** —
  otherwise a player could try all nine digits on a cell and keep a clean sheet, and §5's star
  thresholds would mean nothing. History is deliberately not serialized; reopening a puzzle
  starts it empty.
- ⛔ **A move remembers EVERY cell it changed, not just the entered one.** Entering a digit with
  "Auto-remove candidates" on strips that candidate from up to twenty peers, and a hint does the
  same. `SudokuMove` holds a `{cell: (value, pencil)}` map and `undo()` restores all of them;
  `remember(cell)` is just `rememberGroup([cell])`. Recording only the entered cell used to let
  one Undo put the digit back while leaving the peer pencil marks **destroyed for good** — real
  work silently thrown away. `applyHint` calls `rememberGroup` too, so a spent hint is undoable
  as its own move rather than the next Undo reverting an unrelated earlier one.
  `test/sudoku_ui_test.dart` covers both through the real widget.
- Pencilling a cell that already holds a digit is a no-op (the mark would not render) and is
  ignored rather than recorded as a phantom move.
- The `generate()` fallback for an all-unsolvable dig run starts `bestScore` at **-2**, not -1:
  `-1 > -1` is false, so starting at -1 made the documented fallback dead code that threw `best!`
  instead. No shipped seed hits it (they are verified at build), so the change is byte-identical
  under `--verify`.
- **Erase is in the top bar** next to the pencil, as well as on the pad. The pad has always
  had a ⌫, but it is the tenth key of ten and players do not find it — a player asked for an
  erase button while one was already on screen. Both call `SudokuState.eraseSelected()`.

## 'Highlight duplicates' was retired

Since red-means-wrong, a duplicate in a unit is ALWAYS a wrong (red) cell, so the toggle's only
visible effect was deepening an already-red stain by ~18/255 — an invisible no-op, and its
"meaningful" version (marking the correct cells a wrong digit collides with) fights the hard rule
above. The deeper stain for a wrong-and-duplicated cell is kept, **always on**; `conflicts()`
stays (tests and the board use it). Do not re-add the setting.

## Keyboard: default the caret before an acting key

`_onKey` selects the first playable cell when nothing is selected, before a digit/erase/pencil key
acts — `_enter`/`_erase` bail on a null selection, so the first keystroke on a freshly opened
board used to be dropped (arrows already defaulted through `current`). Desktop only.

## Difficulty is not clue count

A 24-clue grid is usually still a hidden-singles exercise. Difficulty is measured by a
technique ladder; the harder tiers dig several times from one seed and keep whichever attempt
the solver found hardest. That, not clue count, is what makes Expert need locked candidates,
hidden pairs, triples and X-wings.

Re-run `dart run tool/calibrate_sudoku.dart 40` and reset `SudokuGenerator.bands` whenever the
generator changes. The bands are calibrated numbers, not guesses — see `generation.md`.

## Board feel (added in the 2026-08-06 visual pass)

- Selection is a **solid accent fill** with the digit flipped to `t.surface`, no ring. It was
  previously `accentMuted` + a 1.5px ring, within ~0.05 contrast of the peer wash — the cursor
  was genuinely hard to find. Selection > same-digit > peer must read as three distinct steps.
- Tool keys (undo / pencil / erase) live **in the pad slab**, not the app bar. The pencil
  toggle uses an explicit filled-ON / outlined-OFF pill, not `IconButton(isSelected:)`, whose
  M3 tonal container is illegible at 375 px.
- Number pad keys carry a remaining-count badge.
- **The keypad has a ceiling.** The slab takes whatever the board leaves, and a key grew to
  fill it — about 95dp on a tall phone, a keypad louder than the puzzle. Keys cap at
  `_padKeyMax` (64) and the slab is sized to its keys instead of taking the remainder, so the
  surplus goes to the board rather than showing up as a band of empty gold.
- **Same-digit highlighting** is a real tint of the accent (0.34 light / 0.42 dark) — second
  loudest thing on the board after the selected cell. It was `accentMuted`, which measured
  **20 in 255** from the peer wash; two pale blues that close read as one, and it was reported
  as "the setting does nothing".
- Desktop keyboard grid navigation is built in: arrows move and wrap, digits enter, backspace
  clears, space toggles pencil mode.
