import 'dart:math';

/// Connect Four — the game engine and its opponent.
///
/// Pure Dart, no Flutter imports (§ architecture), so the whole of the rules
/// and the computer player can be unit-tested headless and could run in the
/// offline build tool if it ever needed to. There is no generator and no
/// manifest here: Connect Four is a live game, not a puzzle with one verified
/// solution, which is why the module is a `FreePlayModule`.
///
/// `dart:math`'s [Random] is used only by the opponent, for the blunder roll
/// and for breaking ties between equally-good moves so successive games are not
/// identical. It is NOT a level generator, so the "never use Random in a
/// generator" rule (which is about shipped-seed identity) does not apply.

/// The classic board: seven columns wide, six rows tall.
const int kC4Cols = 7;
const int kC4Rows = 6;
const int kC4Cells = kC4Cols * kC4Rows;

/// Four in a row wins.
const int kC4Connect = 4;

/// An empty cell. The two players are 1 and 2.
const int c4Empty = 0;

/// How a game currently stands.
enum C4Result { playing, player1, player2, draw }

int c4Other(int player) => player == 1 ? 2 : 1;

/// A live Connect Four position.
///
/// Cells are stored row-major, row 0 at the TOP, so gravity fills from the
/// bottom (the largest row index). The board owns win detection and turn order;
/// the UI reads [result] and [winningLine] and never has to work them out.
class ConnectFourState {
  /// [kC4Cells] entries: [c4Empty], 1 or 2. Row-major, row 0 is the top.
  final List<int> cells;

  /// Whose turn it is (1 or 2). After a win this holds the winner.
  int current;

  C4Result result;

  /// The four (or more) cell indices that won, for the board to highlight.
  List<int> winningLine;

  /// The last disc dropped, so the board can animate its fall and pulse it.
  int lastMoveCol;
  int lastMoveRow;

  int moveCount;

  ConnectFourState._({
    required this.cells,
    required this.current,
    required this.result,
    required this.winningLine,
    required this.lastMoveCol,
    required this.lastMoveRow,
    required this.moveCount,
  });

  /// An empty board. [first] is the player to move (1 by convention).
  factory ConnectFourState.fresh({int first = 1}) => ConnectFourState._(
        cells: List<int>.filled(kC4Cells, c4Empty),
        current: first,
        result: C4Result.playing,
        winningLine: const [],
        lastMoveCol: -1,
        lastMoveRow: -1,
        moveCount: 0,
      );

  static int indexOf(int row, int col) => row * kC4Cols + col;

  static bool inBounds(int row, int col) =>
      row >= 0 && row < kC4Rows && col >= 0 && col < kC4Cols;

  int cellAt(int row, int col) => cells[indexOf(row, col)];

  bool get isPlaying => result == C4Result.playing;

  bool get isOver => result != C4Result.playing;

  /// The winner (1 or 2), or null for a draw or an unfinished game.
  int? get winner => switch (result) {
        C4Result.player1 => 1,
        C4Result.player2 => 2,
        _ => null,
      };

  /// A column can take a disc while its top cell is empty.
  bool canDrop(int col) =>
      col >= 0 && col < kC4Cols && cellAt(0, col) == c4Empty;

  List<int> get legalColumns =>
      [for (var c = 0; c < kC4Cols; c++) if (canDrop(c)) c];

  /// The row a disc dropped into [col] would come to rest in, or null if the
  /// column is full.
  int? landingRow(int col) {
    if (col < 0 || col >= kC4Cols) return null;
    for (var r = kC4Rows - 1; r >= 0; r--) {
      if (cellAt(r, col) == c4Empty) return r;
    }
    return null;
  }

  /// Drops a disc for [current] into [col]. Returns the row it landed in, or
  /// null if the move was illegal (full column, or the game is already over).
  /// Updates [result], [winningLine] and the turn.
  int? drop(int col) {
    if (!isPlaying) return null;
    final row = landingRow(col);
    if (row == null) return null;

    final player = current;
    cells[indexOf(row, col)] = player;
    moveCount++;
    lastMoveCol = col;
    lastMoveRow = row;

    final line = winningLineThrough(cells, row, col, player);
    if (line != null) {
      result = player == 1 ? C4Result.player1 : C4Result.player2;
      winningLine = line;
      // Deliberately does NOT flip [current]: after a win it names the winner.
    } else if (moveCount >= kC4Cells) {
      result = C4Result.draw;
    } else {
      current = c4Other(player);
    }
    return row;
  }

  ConnectFourState clone() => ConnectFourState._(
        cells: List<int>.of(cells),
        current: current,
        result: result,
        winningLine: List<int>.of(winningLine),
        lastMoveCol: lastMoveCol,
        lastMoveRow: lastMoveRow,
        moveCount: moveCount,
      );

  // ------------------------------------------------------------- persistence

  Map<String, dynamic> toJson() => {
        'cells': cells,
        'current': current,
        'result': result.index,
        'line': winningLine,
        'lastCol': lastMoveCol,
        'lastRow': lastMoveRow,
        'moves': moveCount,
      };

  factory ConnectFourState.fromJson(Map<String, dynamic> json) {
    final rawCells = (json['cells'] as List).cast<int>();
    return ConnectFourState._(
      cells: rawCells.length == kC4Cells
          ? List<int>.of(rawCells)
          : List<int>.filled(kC4Cells, c4Empty),
      current: json['current'] as int? ?? 1,
      result: C4Result.values[json['result'] as int? ?? 0],
      winningLine: (json['line'] as List?)?.cast<int>() ?? const [],
      lastMoveCol: json['lastCol'] as int? ?? -1,
      lastMoveRow: json['lastRow'] as int? ?? -1,
      moveCount: json['moves'] as int? ?? 0,
    );
  }

  // --------------------------------------------------------- win detection

  /// The winning run of four-or-more through ([row], [col]) for [player], or
  /// null. Checks all four axes both ways from the placed disc, which is far
  /// cheaper than scanning the whole board and is all a fresh drop can create.
  static List<int>? winningLineThrough(
    List<int> cells,
    int row,
    int col,
    int player,
  ) {
    const axes = [
      [0, 1], // horizontal
      [1, 0], // vertical
      [1, 1], // diagonal ↘
      [1, -1], // diagonal ↙
    ];
    for (final a in axes) {
      final dr = a[0], dc = a[1];
      final line = <int>[indexOf(row, col)];
      for (var s = 1;; s++) {
        final r = row + dr * s, c = col + dc * s;
        if (!inBounds(r, c) || cells[indexOf(r, c)] != player) break;
        line.add(indexOf(r, c));
      }
      for (var s = 1;; s++) {
        final r = row - dr * s, c = col - dc * s;
        if (!inBounds(r, c) || cells[indexOf(r, c)] != player) break;
        line.insert(0, indexOf(r, c));
      }
      if (line.length >= kC4Connect) return line;
    }
    return null;
  }
}

/// Every length-four window on the board, precomputed once for the heuristic.
final List<List<int>> _windows = _buildWindows();

List<List<int>> _buildWindows() {
  final out = <List<int>>[];
  const axes = [
    [0, 1],
    [1, 0],
    [1, 1],
    [1, -1],
  ];
  for (var r = 0; r < kC4Rows; r++) {
    for (var c = 0; c < kC4Cols; c++) {
      for (final a in axes) {
        final dr = a[0], dc = a[1];
        final endR = r + dr * (kC4Connect - 1);
        final endC = c + dc * (kC4Connect - 1);
        if (!ConnectFourState.inBounds(endR, endC)) continue;
        out.add([
          for (var s = 0; s < kC4Connect; s++)
            ConnectFourState.indexOf(r + dr * s, c + dc * s),
        ]);
      }
    }
  }
  return out;
}

/// The computer opponent: alpha-beta minimax with a positional heuristic.
///
/// Difficulty is two dials — [depth] (how far it looks) and [blunderChance]
/// (how often it throws a move away) — so a ladder of levels can run from
/// "beatable by a child" to "you will have to earn it". Connect Four is a
/// solved game, so the deepest levels play very strongly; the shallow, blundery
/// levels are what make the early ladder winnable.
class ConnectFourAI {
  final int depth;
  final double blunderChance;
  final Random _rng;

  ConnectFourAI({
    required this.depth,
    this.blunderChance = 0,
    Random? rng,
  }) : _rng = rng ?? Random();

  static const double _win = 1e6;
  static const double _inf = 1e9;

  /// Search order: centre columns first. The centre is worth the most and this
  /// makes alpha-beta prune far more, so the deep levels stay fast on a phone.
  static const List<int> _columnOrder = [3, 2, 4, 1, 5, 0, 6];

  /// Chooses a column for [state.current] to play. Always legal.
  ///
  /// The search uses make/unmake on a single working board rather than cloning
  /// the state at every node — cloning a 42-cell list millions of times made
  /// the deep levels take seconds; this makes depth 12 affordable.
  int chooseColumn(ConnectFourState state) {
    final me = state.current;
    final opp = c4Other(me);
    final legal = state.legalColumns;
    if (legal.isEmpty) return 0; // unreachable while the game is playing
    if (legal.length == 1) return legal.first;

    // A win in hand is never passed up, at any difficulty — missing one reads
    // as broken rather than easy.
    for (final c in legal) {
      if (_wins(state.cells, c, me)) return c;
    }

    // The blunder: play a random legal move and see none of what follows. This
    // is the whole reason the easy levels are winnable.
    if (blunderChance > 0 && _rng.nextDouble() < blunderChance) {
      return legal[_rng.nextInt(legal.length)];
    }

    // Stop an immediate loss. The search below also finds this, but the shallow
    // levels do not look far enough, so it is made explicit.
    for (final c in legal) {
      if (_wins(state.cells, c, opp)) return c;
    }

    final cells = List<int>.of(state.cells);
    final filled = state.moveCount;
    var bestScore = -_inf;
    final best = <int>[];
    for (final c in _columnOrder) {
      final row = _landingRow(cells, c);
      if (row < 0) continue;
      final idx = ConnectFourState.indexOf(row, c);
      cells[idx] = me;
      double v;
      if (ConnectFourState.winningLineThrough(cells, row, c, me) != null) {
        v = _win + depth;
      } else if (filled + 1 >= kC4Cells) {
        v = 0;
      } else {
        v = _value(cells, opp, depth - 1, -_inf, _inf, me, filled + 1);
      }
      cells[idx] = c4Empty;
      if (v > bestScore + 1e-6) {
        bestScore = v;
        best
          ..clear()
          ..add(c);
      } else if ((v - bestScore).abs() <= 1e-6) {
        best.add(c);
      }
    }
    // Ties broken at random so games vary; [_columnOrder] already biases the
    // list toward the centre.
    return best[_rng.nextInt(best.length)];
  }

  static int _landingRow(List<int> cells, int col) {
    for (var r = kC4Rows - 1; r >= 0; r--) {
      if (cells[ConnectFourState.indexOf(r, col)] == c4Empty) return r;
    }
    return -1;
  }

  /// Would [player] dropping into [col] win outright? Mutates [cells] to test
  /// and restores it, so it may be passed the live board.
  bool _wins(List<int> cells, int col, int player) {
    final row = _landingRow(cells, col);
    if (row < 0) return false;
    final idx = ConnectFourState.indexOf(row, col);
    cells[idx] = player;
    final win = ConnectFourState.winningLineThrough(cells, row, col, player) != null;
    cells[idx] = c4Empty;
    return win;
  }

  /// Minimax value with alpha-beta, from [me]'s point of view, over the working
  /// board [cells] with [toMove] to play and [filled] discs down. A win is
  /// scored higher the sooner it lands, so the opponent finishes won games.
  double _value(
    List<int> cells,
    int toMove,
    int depth,
    double alpha,
    double beta,
    int me,
    int filled,
  ) {
    if (depth == 0) return _heuristic(cells, me);
    final maximizing = toMove == me;
    var best = maximizing ? -_inf : _inf;
    var any = false;
    for (final c in _columnOrder) {
      final row = _landingRow(cells, c);
      if (row < 0) continue;
      any = true;
      final idx = ConnectFourState.indexOf(row, c);
      cells[idx] = toMove;
      double v;
      if (ConnectFourState.winningLineThrough(cells, row, c, toMove) != null) {
        v = maximizing ? _win + depth : -(_win + depth);
      } else if (filled + 1 >= kC4Cells) {
        v = 0;
      } else {
        v = _value(cells, c4Other(toMove), depth - 1, alpha, beta, me, filled + 1);
      }
      cells[idx] = c4Empty;
      if (maximizing) {
        if (v > best) best = v;
        if (best > alpha) alpha = best;
      } else {
        if (v < best) best = v;
        if (best < beta) beta = best;
      }
      if (beta <= alpha) break;
    }
    return any ? best : 0;
  }

  /// Positional score from [me]'s perspective. Open threes and twos are worth
  /// the most; the centre column is worth holding because it feeds the most
  /// winning lines. Defence is weighted a shade above the mirror-image attack
  /// so the opponent leans toward blocking when the rest is equal.
  double _heuristic(List<int> cells, int me) {
    final opp = c4Other(me);
    var score = 0.0;
    for (final w in _windows) {
      var mine = 0, theirs = 0;
      for (final i in w) {
        final v = cells[i];
        if (v == me) {
          mine++;
        } else if (v == opp) {
          theirs++;
        }
      }
      if (mine > 0 && theirs > 0) continue; // contested, no potential either way
      if (mine == 3) {
        score += 40;
      } else if (mine == 2) {
        score += 6;
      } else if (mine == 1) {
        score += 1;
      }
      if (theirs == 3) {
        score -= 42;
      } else if (theirs == 2) {
        score -= 6;
      } else if (theirs == 1) {
        score -= 1;
      }
    }
    // Centre control.
    const centre = kC4Cols ~/ 2;
    for (var r = 0; r < kC4Rows; r++) {
      final v = cells[ConnectFourState.indexOf(r, centre)];
      if (v == me) {
        score += 4;
      } else if (v == opp) {
        score -= 4;
      }
    }
    return score;
  }
}

/// The AI move, computed from a plain map so it can run in a background isolate
/// via `compute` — the deep levels take long enough that running them on the UI
/// thread would freeze the board and stall the "thinking" spinner. Pure data in,
/// a column out.
int connectFourBestColumn(Map<String, dynamic> args) {
  final state = ConnectFourState.fromJson({
    'cells': (args['cells'] as List).cast<int>(),
    'current': args['current'],
    'moves': args['moves'],
    'result': C4Result.playing.index,
    'line': const <int>[],
    'lastCol': -1,
    'lastRow': -1,
  });
  final ai = ConnectFourAI(
    depth: args['depth'] as int,
    blunderChance: (args['blunder'] as num).toDouble(),
    rng: Random(args['seed'] as int),
  );
  return ai.chooseColumn(state);
}
