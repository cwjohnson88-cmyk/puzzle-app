# Competitor screenshot reference library — index

29 store screenshots on disk, catalogued by direct inspection. Two houses:

- **CRAFT HOUSE** — Good Sudoku, Knotwords (Zach Gage). Confident flat colour,
  huge type, no ornament, no meta-game. Closest to what this app is.
- **CELEBRATION HOUSE** — Sudoku.com, Nonogram.com (Easybrain). Soft blue-grey
  boards, then an explosion of colour at the win. Their *mechanics* are the
  opposite of ours; their *win moment* is what we came here to learn.

Two standing warnings when reading these:

1. Most images carry a **marketing banner strip** across the top ("Tools to
   reduce busywork", "Compete for the Top Spot"). That strip is store artwork,
   not game UI. Judge the interface below it.
2. Rows marked **⛔ NEGATIVE** show mechanics this app must never have —
   leaderboards, other players' names, countdowns, daily-challenge calendars,
   trophies, IAP surfaces. This app is free, fully offline, no sign-in, no ads,
   no network permission. Mine those images for *visual language only*.

**🏆 = the WIN / LEVEL-COMPLETE moment.** Only three images in this library show
it. Go straight to those rows: `sudoku-com/05.png`, `nonogram-com/05.png`,
`nonogram-com/01.png` (adjacent, celebratory but negative on mechanics).

---

## Good Sudoku (Zach Gage) — CRAFT HOUSE

| File | Screen | Visually notable |
|---|---|---|
| `good-sudoku/00.png` | Board mid-play (Good mode) | Board is white-on-white with a checkerboard tint instead of drawn gridlines; the number pad sits on a **full-bleed saturated yellow** slab that occupies a third of the screen. No timer, no score, no chrome at all above the board. |
| `good-sudoku/01.png` | Marketing composite (two devices, board mid-play) | Two tilted phone renders; the readable one shows Arcade mode with a title bar, "Puzzle #5 / Expert", a 28,600 score and **three pink hearts** as the mistake budget. Device-mockup artwork, not a clean UI reference. |
| `good-sudoku/02.png` | Board mid-play, "auto-notes / same-digit" highlight | Whole board washes **peach**, with the digit-4 cells picked out in strong amber; pad slab turns pink. Proof the same layout re-skins entirely by swapping two flat colours — the palette carries the state, not badges or icons. |
| `good-sudoku/03.png` | Board mid-play with dense pencil marks + hint banner | Nine-per-cell candidate grid in grey with the "live" candidates in cyan; a single **cyan full-width strip** between board and pad reads "Hint: Locked Candidate". The teaching surface is one bar, not a modal. |
| `good-sudoku/04.png` | Hint explanation sheet (teaching modal) | Cyan panel slides over the pad, names the technique, defines *cells / column / house* inline with little book glyphs, and offers one black **"Show me"** button. Meanwhile the board yellow-boxes the two subject cells and pink-boxes the eliminations — the modal and the board are pointing at the same thing. |
| `good-sudoku/05.png` | Home / mode select | Black title card ("Good Sudoku", by-line in smaller weight) over a **mint green** menu; modes are enormous navy words — Good, Classic, Arcade — with a book glyph for "learn". The list *is* the typography. No cards, no icons, no tiles. |
| `good-sudoku/06.png` | Marketing-only | "Over 70,000 puzzles!" set in a colossal black grotesk on a faintly gridded off-white. Zero UI. Useful only as evidence of how far they push type scale. |

## Knotwords (Zach Gage) — CRAFT HOUSE

| File | Screen | Visually notable |
|---|---|---|
| `knotwords/00.png` | Board, empty (start state) | Grid drawn as a **thick black slab with a hard offset shadow** on a flat cyan field; section boundaries are heavy solid vs. dotted rules, section letters set small in the top-left of a cell. Reads like a printed object, not a screen. |
| `knotwords/01.png` | Tutorial step — a single section | One 1×4 strip alone on a flat teal field. Deliberate reduction: they will spend a whole screen on one idea. |
| `knotwords/02.png` | Tutorial step — the same strip solved | "WORD" filled in giant black caps; the original clue letters survive as **tiny grey ghosts in the corner** of the filled cells. Filled state keeps its provenance visible. |
| `knotwords/03.png` | Board mid-play (partially solved) | Background flips to purple; solved letters are huge, unsolved cells are empty white, and pale **arrow watermarks** in the background indicate reading direction without any legend text. |
| `knotwords/04.png` | Board complete / solved state | Same board, background now **amber-gold**, every cell filled. Note there is no confetti and no dialog — the *entire screen changing colour* is the celebration. This is the craft-house win moment. |
| `knotwords/05.png` | Marketing-only (brand art) | Mascot rabbit with a phone amid tumbling letter tiles. Its caption is worth reading for positioning: "Thousands of Puzzles / Free to play daily / **No ads**" — the competitor closest to us also sells on absence. |

## Sudoku.com (Easybrain) — CELEBRATION HOUSE

| File | Screen | Visually notable |
|---|---|---|
| `sudoku-com/00.png` | Board mid-play (phone) ⚠️ | Four-column stat header — Difficulty / **Mistakes 2-of-3** / Score / Time — above the board; selected cell in strong blue with its row, column and box washed pale blue; bottom row of labelled icon tools (Undo, Erase, Notes with an ON/OFF pill, Hint with a **count badge**); digits 1–9 as a single row of large blue numerals. ⚠️ mistakes-limit, score and hint-count are consumable/meta mechanics we do not have. |
| `sudoku-com/01.png` | Board mid-play, same layout, Hard | Shows the **same-digit highlight**: every 5 on the board tinted mid-blue, the selected 5 brightest. Three tints of one hue do all the work — selection, peer cells, matching digit — with no borders anywhere. |
| `sudoku-com/02.png` | Difficulty / level select | Six white cards on a **saturated blue gradient**, each a real miniature of a board at that difficulty, titled Easy → Extreme. Preview-as-affordance: the card shows you the clue density instead of describing it. |
| `sudoku-com/03.png` | Statistics screen ⚠️ | Grey rounded rows, blue outline icon, big black number, and a **green ▲delta chip** (red ▼ when worse) per stat. Clean pattern for a purely local stats page — but "Games Won / Best Score" framing leans on a score model we do not have. |
| `sudoku-com/04.png` | Board mid-play with notes ON | Pencil marks are small, blue and corner-placed inside the cell; the Notes pill flips to a filled blue **ON**. The toggle's state is legible from across the room. |
| `sudoku-com/05.png` | **🏆 WIN / LEVEL COMPLETE** ⚠️ | The single best win reference here. Full-bleed blue with a **radial sunburst**, multicoloured confetti drifting across the whole frame, "Level Completed!" in white, and the finished board floating on a **white rounded card with a soft drop shadow** — your solved work presented as the trophy, with your entries in blue and the givens in black so you can see what you did. Below: a streak sentence with the number in gold, and one big white pill CTA. ⚠️ "See All" statistics and the streak brag are meta-progression; keep the sunburst + confetti + solved-board-on-a-card, drop the rest. |
| `sudoku-com/06.png` | Board mid-play (tablet) | Same screen as 00 at tablet width — header type shrinks, board stays square and centred, tools spread wider. Useful purely as a responsive-layout data point. |
| `sudoku-com/07.png` | Board mid-play (tablet), Hard | Tablet twin of 01. Confirms nothing reflows except spacing: one layout, two widths. |

## Nonogram.com (Easybrain) — CELEBRATION HOUSE

| File | Screen | Visually notable |
|---|---|---|
| `nonogram-com/00.png` | Board mid-play (phone) ⚠️ | Clue numbers live in individual **rounded pill capsules** outside the grid; filled cells are dark navy, eliminated cells carry a grey ✕, and the finished region is progressively revealed **in full colour under a diagonal wipe** — the picture literally paints in as you solve. Bottom: a two-state ✕ / ■ segmented pill and a hint button. ⚠️ three red hearts = a life limit. |
| `nonogram-com/01.png` | Daily-challenge calendar ⛔ **NEGATIVE** | Big rendered gold trophy on blue, then a month grid of completed pixel-art thumbnails and "31/31". Mechanically forbidden (dated content implies a live calendar), but the **thumbnail-grid-as-collection** layout is the strongest visual idea in the library for a purely local "levels you have finished" gallery. |
| `nonogram-com/02.png` | Leaderboard / timed event ⛔ **NEGATIVE** | Other players' names (Robert, Kimberly…), star scores, medal ranks and **"Ends in: 7d 23h"**. Every mechanic on this screen is out: other humans, a server, a countdown. Steal only the gold/silver/bronze metal rendering and the confetti burst. |
| `nonogram-com/03.png` | Seasonal event / world map ⛔ **NEGATIVE** | Countdown pill, padlocked level tiles in green/amber/red, arrows tracing grid → finished picture. The **lock-and-unlock progression tiles** and the "grid becomes a picture" storyboard are reusable; the timed event is not. |
| `nonogram-com/04.png` | Board mid-play, hint being used ⚠️ | A hint fires as a **concentric blue ripple** radiating from the revealed cell, and the relevant row-clue and column-clue capsules light up simultaneously. Excellent model for showing *why* a cell is what it is without any text. ⚠️ hint counter badge is a consumable. |
| `nonogram-com/05.png` | **🏆 WIN / LEVEL COMPLETE** ⚠️ | Sunburst + confetti again, "Level Completed!" huge, and the payoff: the finished pixel-art **lion revealed in full colour on a white card with a name tag ("Lion")** below it. The reward is the artwork you uncovered, not a number. ⚠️ "Added to My Collection", "Today's Goals" quest tiles, an 8h 27m reset timer and a locked Secret Level are all live-service furniture — cut every one. |
| `nonogram-com/06.png` | Board mid-play (tablet) | Tablet twin of 00. Clue capsules gain breathing room; grid stays square. |
| `nonogram-com/07.png` | Daily-challenge calendar (tablet) ⛔ **NEGATIVE** | Tablet twin of 01, now with weekday column headers M–S and a three-tab bottom bar (Main / Daily Challenges / My Collection). Same verdict; same one reusable idea (the collection grid). |

---

## What the CRAFT HOUSE does that we do not

- **It lets one flat colour carry the whole state.** `good-sudoku/00.png` (yellow),
  `02.png` (peach + pink), `knotwords/00.png` (cyan), `03.png` (purple) and
  `04.png` (gold) are the same two screens re-flooded. We add widgets to signal
  state; they change the field.
- **It treats completion as a change of light, not a dialog.** `knotwords/04.png`
  is the finished puzzle with the background turned gold — no overlay, no
  confetti, nothing to dismiss. That is a genuinely different celebration model
  from the Easybrain one and it costs nothing offline.
- **Type is the interface.** `good-sudoku/05.png` has no cards, icons or tiles —
  the mode list is three enormous navy words. Compare our home grid of tiles.
- **The board owns the screen; controls own a slab.** In `good-sudoku/00.png` the
  board runs edge-to-edge with no app bar, and every control lives inside one
  colour-blocked region beneath it. No timer, no score, no counters competing
  with the puzzle.
- **It teaches inside the puzzle.** `good-sudoku/03.png` (one hint strip) and
  `04.png` (a sheet that names the technique and simultaneously highlights the
  subject cells on the board) are a real tutor, not a "reveal a cell" button.
- **It keeps provenance visible after a cell is filled.** `knotwords/02.png`
  leaves the clue letters as tiny grey ghosts in the corner of a solved cell.
- **The grid is drawn as a physical object.** `knotwords/00.png` — thick black
  border, hard offset shadow, chamfered corner. Our boards are hairlines.

## What the CELEBRATION HOUSE does that we do not

- **It makes the win a whole designed screen.** `sudoku-com/05.png` and
  `nonogram-com/05.png`: full-bleed colour, radial sunburst, drifting confetti,
  a headline, and the finished work presented on a white card with a soft
  shadow. We currently end a level and move on.
- **It hands your own work back as the trophy.** In `sudoku-com/05.png` the
  solved grid keeps your entries blue and the givens black, so you can read what
  you contributed; in `nonogram-com/05.png` the reward is the picture you
  uncovered, named. This is the single most portable idea in the library — it
  requires no server, no other player and no purchase.
- **It has colour confidence.** `sudoku-com/02.png` and `nonogram-com/01.png`
  run a saturated blue gradient behind white cards without flinching. Our
  surfaces are neutral throughout.
- **Selection state is three tints of one hue and no borders.**
  `sudoku-com/01.png`: selected cell, peer row/column/box, and every matching
  digit, all distinguished by tint alone.
- **A preview beats a label.** `sudoku-com/02.png` puts a real miniature board on
  every difficulty card. `nonogram-com/01.png` grids finished puzzles as
  thumbnails — a local, offline "collection" of everything you have solved is
  the honest version of that screen.
- **Hints are animated explanations.** `nonogram-com/04.png`: a ripple from the
  revealed cell plus both governing clue capsules lighting up at once.
- **Toggle state is unmissable.** The Notes ON/OFF pill in `sudoku-com/00.png`
  vs `04.png`.

### Reject list (do not port, at any size)

Leaderboards and other players' names (`nonogram-com/02.png`), countdown timers
and timed events (`nonogram-com/02.png`, `03.png`, and the 8h 27m reset in
`05.png`), dated daily-challenge calendars (`nonogram-com/01.png`, `07.png`),
daily quest/goal tiles and locked "Secret Level" teases (`nonogram-com/05.png`),
streak brags and cloud statistics (`sudoku-com/05.png`, `03.png`), consumable
hint counts, life/heart budgets and mistake limits (`sudoku-com/00.png`,
`nonogram-com/00.png`, `good-sudoku/01.png`, `02.png`).
