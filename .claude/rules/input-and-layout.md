# Input and phone layout — rules

Pull this before touching any board's gesture handling, or any layout.

## ⛔ Portrait only

`main.dart` locks to `portraitUp`/`portraitDown`. Every board is sized off the shorter screen
edge and stacks its keypad beneath it in a plain, non-scrolling Column — in landscape the
content is taller than the space it is given and the keypad is pushed off-screen. A stress pass
(320×640, 375×812 at text scale up to 2.0, both tiers) is clean in portrait; a landscape control
overflowed **every** board. The app is portrait-tuned throughout, so the lock removes the whole
class rather than re-solving each board for a width nobody plays a puzzle at.

## ⛔ Never use a pan recogniser for board input

This bug shipped **twice**, in two different games.

`onPanStart` reports where a drag was RECOGNISED — about eighteen logical pixels in — **not**
where the finger went down. And a scrollable always beats a child's pan in the gesture arena.

- **Word Search** dropped the first letter of every word: a six-cell trace arrived as five and
  matched nothing.
- **Nonogram**'s drag-to-paint did nothing at all. The grid sits inside two
  `SingleChildScrollView`s, so dragging across five squares painted exactly one — the primary
  input method for the game was dead.

Both are now driven by a raw `Listener` on the whole grid. Nonogram additionally suppresses
scroll physics while a paint is in progress so the two do not fight.

**Kakuro and Minesweeper needed no fixes at all** — both are plain tap input with no drag and
no coordinate mapping, which is precisely where every other board broke.

## Hit-testing: a missed tap passes a "nothing changed" assertion

Cryptogram letter tiles are `HitTestBehavior.opaque`. They were on the default
`deferToChild`, which made the two-pixel gap between the answer box and the letter label —
and the padding around both — dead space. A tap aimed at the middle of a letter, which is
where people aim, hit nothing.

**Treat Flutter's hit-test warning as a failure.** A test asserting "nothing changed" passes
happily when the tap never landed.

Cryptogram also selects a letter when the board opens: the board autofocuses for keyboard
input, so with nothing selected the first key a player pressed was silently discarded.

## Phone layout — learned on a real A42 (360dp wide)

Three things looked fine on desktop and were wrong on a handset. All were invisible to the
widget tests, which run at desktop size.

- The home grid's `childAspectRatio` depends on column count. At one column the desktop ratio
  made each tile over 200dp tall and a phone showed three games.
- The Sudoku number pad computes its height instead of hard-coding 116, and sits in a
  `SafeArea`. The bottom row of keys was clipped by the gesture bar.
- `PlayScreen` drops the game name from the title below 480dp and moves Pause into the
  overflow. With a timer plus the module's own actions the title had about 45dp and rendered
  as "Easy…" — hiding the only part that says which level you are on.

## Touch targets have a floor, and boards scroll

A board that shrinks to fit is a board that shrinks out of usability. Both big boards were
inside scroll views already; they just never used them.

- **Minesweeper Expert (30×16)** fitted to 11dp cells, clamped up to a 14dp floor — a third of
  a fingertip, on the one game where a mis-tap detonates a mine. Floor is a real touch target
  (**34dp**) now.
- **Nonogram Expert (20×20)** came out at 13dp squares. Floor is **26dp** now.
- **Level tiles were 84dp** (four across). A level number is a label, not the thing you came to
  look at, and a sixty-level tier needed a lot of scrolling to scan. `_maxCellExtent` is 62 —
  five across at 375dp, still well over the touch target.

**If you touch any of these, check on a phone, not just the tests.** The golden capture rig
(`testing.md`) renders at 375×812, which catches most of it without a device — but not all.
