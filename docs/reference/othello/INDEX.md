# Othello / Reversi reference screenshots

Real store screenshots of top Othello / Reversi apps (public iTunes Search API).
The gauntlet bar for the Othello build.

**Our app is deliberately FLAT** (see `.claude/rules/visual.md`). These references
are mined for **layout, feature set and clarity**, NOT for 3D texture (felt,
wood, glossy discs). A blind critic judges our flat build on fit-and-finish, not
for failing to be skeuomorphic.

## What the top apps share (the vocabulary to match)

- **Green felt board**, 8×8 grid lines, the four **star points** at the 2/6
  intersections.
- **Black vs white discs** with a visible **flip** (the disc turns over).
- **A score per colour** — a disc swatch and the current disc count for each side.
- **Legal-move hints** for the side to move (dots on playable squares).
- Some show **coordinate labels** (A–H, 1–8) on the edges — an authenticity
  touch, flat-compatible.
- A **last-move marker**.

## The library

| Folder | Style | Notes |
|---|---|---|
| `the-othello` | felt + wood frame, glossy 3D discs | Best board reference. Coordinate labels, star points, black/white score boxes, mid-flip disc. Texture is a negative (we stay flat). |
| `othello-the-official-game` | official | board + menus |
| `piccolo-othello` | clean | modern take |
| `reversi` / `reversi-classic-game` | classic | multiple skins |

## Our own side (for blind comparison)

- `test/goldens/othello_board_{light,dark}.png` — mid-game board.
- `test/goldens/othello_match_{light,dark}.png` — the match screen.
- `test/goldens/othello_lobby_{light,dark}.png` — the entry screen.
Regenerate with `flutter test --update-goldens test/golden_capture_test.dart`.
