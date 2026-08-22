import 'dart:math';

/// Othello (Reversi) — the game engine and its opponent.
///
/// Pure Dart, no Flutter imports, so the rules and the computer player are
/// unit-testable headless. Like Connect Four this is a live game, not a puzzle
/// with one verified solution, so the module is a `FreePlayModule` with no
/// generator and no manifest.
///
/// `dart:math`'s [Random] is used only by the opponent (blunder roll + breaking
/// ties), never as a level generator, so the "no Random in a generator" rule
/// does not apply.

const int kOthelloSize = 8;
const int kOthelloCells = kOthelloSize * kOthelloSize;

/// An empty square. The two players are 1 (dark, moves first) and 2 (light).
const int oEmpty = 0;
const int oDark = 1;
const int oLight = 2;

enum OthelloResult { playing, player1, player2, draw }

int oOther(int player) => player == oDark ? oLight : oDark;

/// The eight ray directions as (dRow, dCol).
const List<List<int>> _dirs = [
  [-1, -1], [-1, 0], [-1, 1],
  [0, -1], [0, 1],
  [1, -1], [1, 0], [1, 1],
];

/// A live Othello position. Row-major, row 0 at the top.
class OthelloState {
  final List<int> cells;
  int current;
  OthelloResult result;

  /// The square of the last disc placed (-1 none), and the discs it flipped —
  /// for the board to animate the flip and mark the move.
  int lastMove;
  List<int> lastFlipped;

  /// True when the last move left the OTHER player with no move, so their turn
  /// was skipped. The UI announces the pass, then this stays informational.
  bool opponentPassed;

  OthelloState._({
    required this.cells,
    required this.current,
    required this.result,
    required this.lastMove,
    required this.lastFlipped,
    required this.opponentPassed,
  });

  /// The standard opening: four discs in the centre, dark to move.
  factory OthelloState.fresh() {
    final cells = List<int>.filled(kOthelloCells, oEmpty);
    cells[indexOf(3, 3)] = oLight;
    cells[indexOf(3, 4)] = oDark;
    cells[indexOf(4, 3)] = oDark;
    cells[indexOf(4, 4)] = oLight;
    return OthelloState._(
      cells: cells,
      current: oDark,
      result: OthelloResult.playing,
      lastMove: -1,
      lastFlipped: const [],
      opponentPassed: false,
    );
  }

  static int indexOf(int row, int col) => row * kOthelloSize + col;
  static bool inBounds(int row, int col) =>
      row >= 0 && row < kOthelloSize && col >= 0 && col < kOthelloSize;

  int cellAt(int row, int col) => cells[indexOf(row, col)];

  bool get isPlaying => result == OthelloResult.playing;
  bool get isOver => result != OthelloResult.playing;

  int count(int player) => cells.where((c) => c == player).length;

  int? get winner => switch (result) {
        OthelloResult.player1 => oDark,
        OthelloResult.player2 => oLight,
        _ => null,
      };

  /// The discs a move at [index] by [player] would flip. Empty if the move is
  /// illegal (off-board, occupied, or flips nothing).
  static List<int> flipsFor(List<int> cells, int index, int player) {
    if (cells[index] != oEmpty) return const [];
    final opp = oOther(player);
    final row = index ~/ kOthelloSize, col = index % kOthelloSize;
    final flips = <int>[];
    for (final d in _dirs) {
      final line = <int>[];
      var r = row + d[0], c = col + d[1];
      while (inBounds(r, c) && cells[indexOf(r, c)] == opp) {
        line.add(indexOf(r, c));
        r += d[0];
        c += d[1];
      }
      if (line.isNotEmpty && inBounds(r, c) && cells[indexOf(r, c)] == player) {
        flips.addAll(line);
      }
    }
    return flips;
  }

  bool hasLegalMoves(int player) {
    for (var i = 0; i < kOthelloCells; i++) {
      if (cells[i] == oEmpty && flipsFor(cells, i, player).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  List<int> legalMovesFor(int player) => [
        for (var i = 0; i < kOthelloCells; i++)
          if (cells[i] == oEmpty && flipsFor(cells, i, player).isNotEmpty) i,
      ];

  List<int> get legalMoves => legalMovesFor(current);

  bool isLegal(int index) =>
      isPlaying && flipsFor(cells, index, current).isNotEmpty;

  /// Plays [index] for [current], flipping the outflanked discs and advancing
  /// the turn (skipping a player with no move; ending on a double-pass or a
  /// full board). Returns the flipped discs, or null if the move was illegal.
  List<int>? play(int index) {
    if (!isPlaying) return null;
    final flips = flipsFor(cells, index, current);
    if (flips.isEmpty) return null;

    cells[index] = current;
    for (final f in flips) {
      cells[f] = current;
    }
    lastMove = index;
    lastFlipped = flips;

    final opp = oOther(current);
    if (hasLegalMoves(opp)) {
      current = opp;
      opponentPassed = false;
    } else if (hasLegalMoves(current)) {
      // The opponent has no move and is skipped; the mover goes again.
      opponentPassed = true;
    } else {
      _finish();
    }
    return flips;
  }

  void _finish() {
    final d = count(oDark), l = count(oLight);
    result = d > l
        ? OthelloResult.player1
        : d < l
            ? OthelloResult.player2
            : OthelloResult.draw;
  }

  OthelloState clone() => OthelloState._(
        cells: List<int>.of(cells),
        current: current,
        result: result,
        lastMove: lastMove,
        lastFlipped: List<int>.of(lastFlipped),
        opponentPassed: opponentPassed,
      );

  Map<String, dynamic> toJson() => {
        'cells': cells,
        'current': current,
        'result': result.index,
        'last': lastMove,
        'flipped': lastFlipped,
        'passed': opponentPassed,
      };

  factory OthelloState.fromJson(Map<String, dynamic> json) {
    final raw = (json['cells'] as List).cast<int>();
    return OthelloState._(
      cells: raw.length == kOthelloCells
          ? List<int>.of(raw)
          : OthelloState.fresh().cells,
      current: json['current'] as int? ?? oDark,
      result: OthelloResult.values[json['result'] as int? ?? 0],
      lastMove: json['last'] as int? ?? -1,
      lastFlipped: (json['flipped'] as List?)?.cast<int>() ?? const [],
      opponentPassed: json['passed'] as bool? ?? false,
    );
  }
}

/// The computer opponent: alpha-beta minimax over a positional + mobility
/// evaluation, with corner-first move ordering so the deep levels stay fast.
///
/// Difficulty is [depth] and [blunderChance], the same two dials Connect Four
/// uses, so the ladder runs from beatable-by-a-beginner to genuinely strong.
class OthelloAI {
  final int depth;
  final double blunderChance;
  final Random _rng;

  OthelloAI({required this.depth, this.blunderChance = 0, Random? rng})
      : _rng = rng ?? Random();

  static const double _inf = 1e9;

  /// Classic Othello square weights: corners are gold, the squares next to them
  /// are traps, edges are good, the centre is neutral.
  static const List<int> weights = [
    120, -20, 20, 5, 5, 20, -20, 120,
    -20, -40, -5, -5, -5, -5, -40, -20,
    20, -5, 15, 3, 3, 15, -5, 20,
    5, -5, 3, 3, 3, 3, -5, 5,
    5, -5, 3, 3, 3, 3, -5, 5,
    20, -5, 15, 3, 3, 15, -5, 20,
    -20, -40, -5, -5, -5, -5, -40, -20,
    120, -20, 20, 5, 5, 20, -20, 120,
  ];

  /// Picks a move for [state.current]. Always a legal square.
  ///
  /// The search uses make/unmake (place a disc and its flips, recurse, then put
  /// the board back) on one working array rather than cloning the state at every
  /// node — cloning a 64-cell board millions of times made the deep levels take
  /// seconds.
  int chooseMove(OthelloState state) {
    final me = state.current;
    final moves = state.legalMoves;
    if (moves.length == 1) return moves.first;

    if (blunderChance > 0 && _rng.nextDouble() < blunderChance) {
      return moves[_rng.nextInt(moves.length)];
    }

    final cells = List<int>.of(state.cells);
    final empties = cells.where((c) => c == oEmpty).length;
    final ordered = [...moves]..sort((a, b) => weights[b].compareTo(weights[a]));
    final opp = oOther(me);
    var bestScore = -_inf;
    final best = <int>[];
    for (final m in ordered) {
      final flips = OthelloState.flipsFor(cells, m, me);
      cells[m] = me;
      for (final f in flips) {
        cells[f] = me;
      }
      final v = _value(cells, opp, depth - 1, -_inf, _inf, me, empties - 1);
      cells[m] = oEmpty;
      for (final f in flips) {
        cells[f] = opp;
      }
      if (v > bestScore + 1e-6) {
        bestScore = v;
        best
          ..clear()
          ..add(m);
      } else if ((v - bestScore).abs() <= 1e-6) {
        best.add(m);
      }
    }
    return best[_rng.nextInt(best.length)];
  }

  /// Minimax value with alpha-beta over the working board [cells], [toMove] to
  /// play, from [me]'s perspective. A player with no move passes (no ply spent);
  /// both with no move is terminal.
  double _value(
    List<int> cells,
    int toMove,
    int depth,
    double alpha,
    double beta,
    int me,
    int empties,
  ) {
    final moves = _legalMoves(cells, toMove);
    if (moves.isEmpty) {
      final opp = oOther(toMove);
      if (!_hasAnyMove(cells, opp)) return _terminal(cells, me);
      return _value(cells, opp, depth, alpha, beta, me, empties); // forced pass
    }
    if (depth == 0) return _heuristic(cells, me);

    moves.sort((a, b) => weights[b].compareTo(weights[a]));
    final maximizing = toMove == me;
    final opp = oOther(toMove);
    var best = maximizing ? -_inf : _inf;
    for (final m in moves) {
      final flips = OthelloState.flipsFor(cells, m, toMove);
      cells[m] = toMove;
      for (final f in flips) {
        cells[f] = toMove;
      }
      final v = _value(cells, opp, depth - 1, alpha, beta, me, empties - 1);
      cells[m] = oEmpty;
      for (final f in flips) {
        cells[f] = opp;
      }
      if (maximizing) {
        if (v > best) best = v;
        if (best > alpha) alpha = best;
      } else {
        if (v < best) best = v;
        if (best < beta) beta = best;
      }
      if (beta <= alpha) break;
    }
    return best;
  }

  static List<int> _legalMoves(List<int> cells, int player) => [
        for (var i = 0; i < kOthelloCells; i++)
          if (cells[i] == oEmpty && _canFlip(cells, i, player)) i,
      ];

  static int _mobility(List<int> cells, int player) {
    var n = 0;
    for (var i = 0; i < kOthelloCells; i++) {
      if (cells[i] == oEmpty && _canFlip(cells, i, player)) n++;
    }
    return n;
  }

  static bool _hasAnyMove(List<int> cells, int player) {
    for (var i = 0; i < kOthelloCells; i++) {
      if (cells[i] == oEmpty && _canFlip(cells, i, player)) return true;
    }
    return false;
  }

  /// Whether [player] placing at [index] would flip anything — early-exiting at
  /// the first bracketing ray and allocating nothing, unlike [OthelloState
  /// .flipsFor] which builds the flip list. Move generation and mobility only
  /// need existence, and they dominate the search cost.
  static bool _canFlip(List<int> cells, int index, int player) {
    final opp = oOther(player);
    final row = index ~/ kOthelloSize, col = index % kOthelloSize;
    for (final d in _dirs) {
      var r = row + d[0], c = col + d[1];
      var sawOpp = false;
      while (OthelloState.inBounds(r, c) &&
          cells[OthelloState.indexOf(r, c)] == opp) {
        r += d[0];
        c += d[1];
        sawOpp = true;
      }
      if (sawOpp &&
          OthelloState.inBounds(r, c) &&
          cells[OthelloState.indexOf(r, c)] == player) {
        return true;
      }
    }
    return false;
  }

  /// A finished game is scored by the disc margin, dwarfed by a fixed win/loss
  /// bonus so the opponent always prefers winning to a fat losing margin.
  double _terminal(List<int> cells, int me) {
    final opp = oOther(me);
    var mine = 0, theirs = 0;
    for (final c in cells) {
      if (c == me) {
        mine++;
      } else if (c == opp) {
        theirs++;
      }
    }
    final diff = mine - theirs;
    if (diff > 0) return 100000.0 + diff;
    if (diff < 0) return -100000.0 + diff;
    return 0;
  }

  double _heuristic(List<int> cells, int me) {
    final opp = oOther(me);
    var positional = 0;
    for (var i = 0; i < kOthelloCells; i++) {
      final v = cells[i];
      if (v == me) {
        positional += weights[i];
      } else if (v == opp) {
        positional -= weights[i];
      }
    }
    // Mobility: more moves than the opponent is a real edge, especially early.
    final mobility = 8 * (_mobility(cells, me) - _mobility(cells, opp));
    return positional + mobility.toDouble();
  }
}

/// The AI move, computed from a plain map so it can run in a background isolate
/// via `compute` — the deeper levels take long enough that the UI thread would
/// stutter otherwise. Pure data in, a board index out.
int othelloBestMove(Map<String, dynamic> args) {
  final state = OthelloState.fromJson({
    'cells': (args['cells'] as List).cast<int>(),
    'current': args['current'],
    'result': OthelloResult.playing.index,
    'last': -1,
    'flipped': const <int>[],
    'passed': false,
  });
  final ai = OthelloAI(
    depth: args['depth'] as int,
    blunderChance: (args['blunder'] as num).toDouble(),
    rng: Random(args['seed'] as int),
  );
  return ai.chooseMove(state);
}
