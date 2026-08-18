# Open items

Pull this when picking the next piece of work.

## Owed to the spec (§14)

- **App name and icon.** Still unchosen.
- **Cryptogram vs Codeword** — one module or two.
- **Web gameplay is unverified interactively.** The app boots, the drift WASM database
  initialises, and nothing goes off-origin, but nobody has played a puzzle in a browser.
- **iOS has never been built.**

Closed since v0.2: type family (now `PuzzleSans`), manifest search cost (240 Sudoku seeds in
~6s, not a concern), desktop keyboard grid navigation, web build.

## Known and unfixed

- **A 20×20 nonogram on a phone is mostly gutter** whatever you do. The real answer is a
  **sticky clue gutter** that stays put while the grid scrolls under it. Not built — it would
  sit on top of the `Listener`-based painting path, which is delicate.
- **Jigsaw clips the source image per piece per frame.** Outlines are cached; §8's suggestion
  of caching each piece as a *texture* has not been done. 400+ pieces on a mid-range phone is
  the case to measure before assuming it is fine.
- Two gaps a critic named in the visual pass and nobody has closed: **home tile titles are only
  ~17% of tile height**, and the **number-pad slab wastes ~105px on dead bands** above and
  below the keys.
- **One unexplained Windows exit.** A smoke-run exited code 0 inside 20s where it normally
  stays up. Three immediate re-runs were fine and the exit code was clean rather than the
  `0xC0000005` access-violation signature. Not reproduced.

## Closed in the 2026-08-18 audit follow-up

All five deferred minors were fixed and tested:

- **Kakuro first-tap grid shift** — the totals row is reserved whenever totals are on (renders a
  blank placeholder line when nothing is selected), so the pad height is constant and the centred
  grid no longer jumps up on the first tap.
- **Kakuro clue contrast** — the sums were `surface` (white-on-grey light / near-black-on-grey
  dark), both ~3.3:1. Now `textPrimary` (readable ink either theme), and a new `clueWall` token
  darkens the dark-theme wall so the light sums clear AA. **Measured: 5.35:1 light, 7.44:1 dark.**
- **Sudoku "Highlight duplicates" retired** — an invisible no-op under red-means-wrong. The deeper
  stain for a wrong-and-duplicated cell is kept, always on. `conflicts()` stays (tests use it).
- **Sudoku desktop first keypress** — `_onKey` defaults the caret to the first playable cell before
  a digit/backspace acts, so the first keystroke on a freshly opened board is no longer dropped.
- **`KakuroSolver.nextPlacement`** deleted (dead, unreferenced, its doc lied).

## Standing audit questions

Worth re-running whenever the relevant area is touched:

- **Does any board let the shell count a mistake it never shows?** Wrong twice already.
- **Does every `GameSetting` have something that reads it?** One toggle did nothing; two more
  did something invisible.
- **Has this been looked at on the hardest tier, mid-play?** Everything was only ever checked
  on level 1 of the easiest tier until it wasn't, and that one pass found five real defects.
- **Is the difficulty band measured or guessed?** Guessed three times so far.
