# Jigsaw — rules and hard-won geometry

Pull this before touching `lib/games/jigsaw/**`.

The only `FreePlayModule`. `showsTimer => false` — time is still tracked and reported on
the completion sheet, it just does not tick at you while you work. Any module may decline
the clock the same way; `PlayScreen` derives the pause button and the three-dot overflow
from `showsTimer`, so a module without a clock has nothing to pause and both disappear.
Locked down by `test/play_chrome_test.dart`, with Sudoku as the control.

## ⚠️ Pieces did not actually interlock until 2026-08-05

`_edge` built its outward normal as `(-uy, ux)` — the negative of the real one for a
clockwise trace — then used `flip` to correct it, which fixed bottom and left and left top
and right pointing inward. A tab and the socket it belongs in therefore bulged the SAME
way, each into the other's territory. Assembled it looked fine, because two overlapping
pieces draw the same picture twice; a pair that came out socket-to-socket left a hole
through to the mat.

It is `(uy, -ux)` with no flip now, and `flip` means only "this side is traced from the far
end". **If you touch the tab curve, the seam-sampling test is the one that matters** — it
samples both sides of every seam and demands they coincide. The tab enum being correctly
inverted proves nothing, which is how this survived for months.

## The tiling test is the other one that matters

Samples the board and counts how many pieces claim each point: never two (a point exactly
on a shared cut reads as inside both, so a genuine overlap has to survive being nudged),
and under 0.5% uncovered, which is the vertex pinpricks. Together with seam-coincidence,
that is what keeps the geometry honest.

## Geometry

- **Interior edges are generated once and shared inverted.** That is what makes pieces
  actually interlock.
- **The lattice wanders and corners are filleted.** Vertices are pushed off the tidy grid
  (`JigsawCut.vertexJitter`) so rows and columns bend and no two pieces are the same
  rectangle underneath — a straight lattice looked like graph paper. Vertices on the frame
  slide ALONG it but never off it, and the picture's four corners are pinned, so the puzzle
  stays the shape of the photograph.
- **An exact tiling cannot have four rounded corners.** Four pieces meet at every vertex and
  their corner angles must sum to a full turn. A real die-cut puzzle resolves this the same
  way: the blade has a radius and there is a pinprick where four pieces meet.
  `PieceShape.corner` is 0.16 of tab depth, which at any realistic piece count leaves a hole
  well under a pixel.
- Because of the fillet, `sidePath` returns the shared cut ONLY — trimmed by the corner
  radius at both ends — and `pathFor` adds the corner arcs. **The seam is shared; the
  fillets belong to the piece.** Keep it that way or neighbours stop matching.
- The drawing surface is inset by `marginFor` (tab + wander), not by the tab: a corner that
  has wandered carries its tab further out. Every painter and source rect uses the margin.
- **The cut varies per edge** (`EdgeShape`): where the neck sits, how wide, how deep, how far
  the head leans. Every tab identical read as machine-stamped and gave the player nothing to
  recognise a piece by. Shapes are DERIVED from the cut's own tab pattern, not stored — so
  the saved format is unchanged, puzzles cut before this get the varied cut on reopen, and
  the same puzzle is always cut the same way. Both pieces sharing an edge read the same slot,
  which is what keeps the interlock exact. Shape is pure appearance; placement is grid
  arithmetic.

## Input and view

- **All drag positions are GLOBAL, converted once in `_toBoard`.** They used to be mixed:
  the tray passed a global position into a board-local conversion, so every piece dragged
  out of the tray landed low by exactly the app bar height ÷ board scale. Board-originated
  drags were fine, which is why unit tests never saw it. Do not reintroduce a local path.
- **One `onScale` recogniser handles everything**: one finger on a piece drags it, one finger
  on empty board pans, two fingers zoom about the focal point. `onPan` and `onScale` together
  fight over the same pointers.
- **The board opens fitted and only zooms in.** The fitted size is the floor.
- **The board cannot be nudged at the opening size.** `_clampPan` centres whichever axis
  still fits and clamps the axis that overflows, so panning only becomes possible once
  zooming in has pushed part of the mat off-screen, and the mat never slides into empty space.
- **Snapping needs a floor in SCREEN terms.** A fraction of a piece is right for big pieces
  and hopeless for small: at 405 pieces the target was ~8 screen px, well under a fingertip,
  so a piece dropped exactly where it belonged just sat there. The board passes
  `minimumSnap: 26 / scale` and `dropOnBoard` takes whichever is larger. `snapTolerance` was
  also being ignored entirely (hardcoded 0.25); it is wired now, default 0.4.
- **A piece cannot be slid off the mat.** `dropOnBoard` runs the target through
  `clampToBoard`, and `fromJson` clamps every loose piece on the way in, rescuing anything an
  older build stranded. The clamp accounts for the whole group so joined pieces are never
  pulled apart. The live drag is deliberately NOT clamped — a piece must be able to leave the
  mat visually on its way to the drawer.
- **A loose piece dropped over the tray goes back in the drawer**, filed in piece order rather
  than appended. It used to slide *behind* the tray, which looked exactly like the piece had
  been swallowed. `_endDrag` checks the tray's own RenderBox first.

## Rendering

- **Board and tray are `CustomPainter`, never one widget per piece.**
- Piece outlines are cached on `JigsawState.piecePath`; side outlines cached beside them.
  Four cubics per piece rebuilt every frame was the obvious waste at 400 pieces.
- **Depth is per-SIDE, not per-piece.** A piece in the drawer, in hand, or loose on the mat is
  an object: blurred drop shadow, diagonal gloss, and a bevel drawn as a stroke clipped to its
  own outline so only the inner half lands and the edge reads as a rounded lip. A **placed**
  piece is lit only where it still borders empty space — `JigsawState.isJoined` decides per
  side, `PieceShape.sidePath` supplies one side at a time. A side butted against another
  placed piece gets nothing, so joined pieces melt into one continuous picture; the outer
  frame is a straight cut and gets a clean hard line, not a lip. Face gloss stays off placed
  pieces entirely — a gradient per piece across an assembled region reads as patchwork.
- **Preview is a three-way cycle**, not a toggle: off → full colour → faded guide → off. Full
  colour SUSPENDS placing, because dropping pieces onto an opaque copy of the finished picture
  is nonsense; the tray says so rather than silently ignoring drags. Sessions saved before the
  cycle reopen as the guide.
- Tray piece size is a player setting (Small/Medium/Large/Largest); tray height follows the
  tile. The control sits **on the tray**, next to Edges and Preview, as well as in Settings —
  a setting nobody can find is a setting that does not exist. That is what
  `ShellAccess.setSettingValue` was added for.

## ⛔ Pieces never rotate

An audit turned up a 'Rotate pieces' toggle in Settings that nothing read. It was **removed
rather than implemented**: the geometry, the snapping and the tray all assume a piece sits the
way it was cut, and on a phone a piece you have to find AND turn is a different, much harder
game. `test/jigsaw_test.dart` pins the exposed keys so it cannot creep back.

(An old `jigsaw.rotation` row may still sit in a player's settings table; nothing reads it.)

## Still open

Jigsaw still clips the source image per piece per frame. Outlines are cached; §8's suggestion
of caching each piece as a *texture* has not been done. 400+ pieces on a mid-range phone is
the case to measure before assuming it is fine.
