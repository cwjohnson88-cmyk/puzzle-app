import '../../games/connectfour/connectfour_module.dart';
import '../../games/cryptogram/cryptogram_module.dart';
import '../../games/jigsaw/jigsaw_module.dart';
import '../../games/kakuro/kakuro_module.dart';
import '../../games/minesweeper/minesweeper_module.dart';
import '../../games/nonogram/nonogram_module.dart';
import '../../games/othello/othello_module.dart';
import '../../games/sudoku/sudoku_module.dart';
import '../../games/wordsearch/wordsearch_module.dart';
import 'game_module.dart';

/// The installed modules, in home-screen order.
///
/// This is the only place the shell knows which games exist. Nothing in
/// `games/` may import another game (§2) — the registry is the seam.
// Ordered so adjacent tiles never share a hue family (see GameIdentities.all):
// gold, violet, green, orange, blue, ash, felt-green, grape, cyan.
final List<GameModule> installedModules = <GameModule>[
  SudokuModule(),
  NonogramModule(),
  KakuroModule(),
  CryptogramModule(),
  JigsawModule(),
  MinesweeperModule(),
  OthelloModule(),
  ConnectFourModule(),
  WordSearchModule(),
];

GameModule? moduleById(String id) {
  for (final m in installedModules) {
    if (m.id == id) return m;
  }
  return null;
}

Iterable<LadderModule> get ladderModules =>
    installedModules.whereType<LadderModule>();

Iterable<FreePlayModule> get freePlayModules =>
    installedModules.whereType<FreePlayModule>();
