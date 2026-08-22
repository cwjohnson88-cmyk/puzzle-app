# Connect Four reference screenshots

Real store screenshots of top "Connect 4 / Four in a Row" apps, pulled from the
public iTunes Search API (`scratchpad/fetch_c4.py`). The gauntlet bar for the
Connect Four build.

**Our app is deliberately FLAT** (see `.claude/rules/visual.md`): flat fills, no
gradients on chrome, calm boards. So these references are mined for **layout,
feature set and clarity**, NOT for 3D texture. A blind critic must judge our flat
build on fit-and-finish, not penalise it for not being glossy plastic — matching
the skeuomorphic texture would break the house style.

## What the top apps share (the vocabulary to match)

- **Molded hole rims.** Every empty slot has a beveled lip — lighter at the top,
  darker at the bottom — so the frame reads as a physical moulding, not a flat
  sheet with circles punched in it.
- **Glossy coins** with a rim and a highlight; two strongly-distinct colours.
- **Holes are windows** — see-through to the background (blue plastic style) or
  dark-recessed (wood style).
- **Clear turn feedback:** player labels with a coin swatch each, a running score
  counter between them, and a **directional arrow** marking whose turn / which
  column is live.
- **A won game is celebrated** — the four are marked (glow / line).

## The library

| Folder | App / seller | Style | Notes |
|---|---|---|---|
| `four-in-a-row-connect` | Four In A Row Connect — MobilityWare | 3D glossy blue plastic | Best board reference. See-through holes, green turn arrow, "Player 1 / Player 2" with coin swatches. Texture is a negative (we stay flat). |
| `four-in-a-row-pro` | Four in a Row Pro — Fino Soft | wood, recessed dark holes | Score counter `0:1` between "Player" and "AI" pills; small up-arrow drop cue. |
| `four-in-a-row-classic-games` | Four in a Row Classic — (various) | mixed | multiple board skins. |
| `4-in-a-row-classic-board-game` | 4 in a Row — Mediaflex | classic board | few shots. |
| `four-in-a-row-connect-lines` | Connect Lines — DonkeyCat | ⛔ NEGATIVE | online accounts, points, "Pro account", leaderboards, friends — everything this app must never have. Marketing mockups, not game UI. |

## Our own side (for blind comparison)

- `test/goldens/connectfour_board_{light,dark}.png` — the board, driven to a win.
- `test/goldens/connectfour_lobby_{light,dark}.png` — the entry screen.
Regenerate with `flutter test --update-goldens test/golden_capture_test.dart`.
