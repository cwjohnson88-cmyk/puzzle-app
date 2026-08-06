# tool/fonts

`build_puzzle_sans.py` derives the three `assets/fonts/PuzzleSans-*.ttf` files
from Montserrat. It exists so those binaries are reproducible rather than
mystery assets checked in by somebody who is no longer around to explain them.

**This is design-time only.** It is not part of `flutter build`, CI never runs
it, and `fonttools` is **not** a dependency of this app — nothing in `pubspec.yaml`
or the shipped APK knows Python exists. Run it only when the family needs
rebuilding.

```
python tool/fonts/build_puzzle_sans.py <directory containing Montserrat-*.ttf>
```

It writes `PuzzleSans-Regular.ttf`, `PuzzleSans-Bold.ttf` and
`PuzzleSans-Black.ttf` into `assets/fonts/`, and prints the tabular advance it
solved for each weight. If that advance changes, `Type.digitAdvanceEm` in
`lib/shell/theme/tokens.dart` has to change with it — the level grid sizes its
numerals against that number, and under-reserving clips a two-digit level.

What it changes and why is in `assets/fonts/NOTICE.md`. The short version:
Montserrat clears three of VISUAL_BAR §4.40's five letterform tests as drawn,
so the script closes the `4`, gives the capital `I` crossbars, and re-spaces the
figures onto one tabular advance.

## Verifying a rebuild

The letterform tests are checkable without opening a font editor, and were
checked this way rather than by eye — an eyeball reading of Montserrat's `4`
said "closed" and the flood fill said otherwise.

- **closed `4`** — render the glyph, flood-fill the white from the image border,
  and count what white is left. `0` and `A` are the controls: each must report
  exactly one enclosed counter. A closed `4` reports one; an open one reports
  none.
- **uncrossed `7`** — same test, must report none.
- **crossbarred `I`** — compare the ink width of `I` against `l`. Below about
  2× and the bars are not doing their job.
- **circular bowls** — width over height of the `0`/`6`/`8`/`9` glyph bounds.
  The bundled Bold measures 0.87 / 0.79 / 0.80 / 0.79.
- **tabular figures** — every one of the ten digit advances in `hmtx` must be
  identical.

## Source

Montserrat is under the SIL Open Font License 1.1 with 'Montserrat' as a
Reserved Font Name, which is why the output carries a different name. Any copy
of Montserrat works as input; the version this was built from reports 380
glyphs and 2048 units per em.
