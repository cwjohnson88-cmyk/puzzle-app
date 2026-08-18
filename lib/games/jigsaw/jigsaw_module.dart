import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import 'jigsaw_gallery.dart';
import 'jigsaw_image.dart';
import 'jigsaw_state.dart';

export 'jigsaw_geometry.dart'
    show JigsawCut, PieceShape, PieceEdges, PieceSide, Tab;
export 'jigsaw_state.dart' show JigsawState, Piece, PreviewMode;

/// Phase 7 (§12): the largest and most independent module, and the only
/// [FreePlayModule]. It has no tiers, no levels, no par and no stars, and the
/// progression and scoring services skip it entirely — that separation is the
/// whole reason the contract was split in v0.2.
class JigsawModule extends FreePlayModule {
  static const int version = 1;

  static const edgesFirst = GameSetting(
    key: 'edges_first',
    label: 'Start with edge pieces only',
    type: SettingType.toggle,
    defaultValue: false,
  );

  /// §8 requires tray pieces to render at a fixed readable size independent of
  /// board zoom. How readable is a matter of eyesight and screen, so it is the
  /// player's call. "Small" is what the tray shipped as.
  static const trayPieceSize = GameSetting(
    key: 'tray_piece_size',
    label: 'Tray piece size',
    type: SettingType.choice,
    defaultValue: 'Small',
    choices: ['Small', 'Medium', 'Large', 'Largest'],
  );

  static double trayTileFor(Object? choice) => switch (choice) {
        'Largest' => 132.0,
        'Large' => 110.0,
        'Medium' => 88.0,
        _ => 68.0,
      };

  /// How close counts as close enough, as a fraction of a piece. Higher is
  /// more forgiving; the board also enforces a floor in screen terms so small
  /// pieces stay catchable.
  static const snapTolerance = GameSetting(
    key: 'snap_tolerance',
    label: 'Snap distance',
    type: SettingType.slider,
    defaultValue: 0.4,
    min: 0.15,
    max: 0.7,
    divisions: 11,
  );

  /// §8's piece counts. The label is a target; the true count depends on the
  /// image's aspect ratio and is shown on the setup screen.
  static const List<int> phoneCounts = [12, 24, 48, 96, 150, 240, 400];
  static const List<int> largeCounts = [
    12,
    24,
    48,
    96,
    150,
    240,
    400,
    600,
    1000,
  ];

  static bool get isLargeScreenPlatform {
    if (kIsWeb) return true;
    return Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  }

  @override
  String get id => 'jigsaw';

  @override
  String get displayName => 'Jigsaw';

  @override
  IconData get icon => Icons.extension_outlined;

  @override
  int get generatorVersion => version;

  /// The reason this module exists as a separate contract.
  @override
  bool get supportsConcurrentSessions => true;

  /// No clock on the board. The time is still recorded and still reported on
  /// the completion sheet at the end; it just does not sit there counting.
  @override
  bool get showsTimer => false;

  /// The imported photo and its thumbnail live on disk, not in the database, so
  /// deleting the session row alone would orphan them. This is what the gallery
  /// delete, a progress reset, and finishing a puzzle all route through.
  @override
  Future<void> disposeSessionResources(GameSession session) async {
    final state = session.boardState as JigsawState;
    await JigsawImages.discard(state.imagePath, state.thumbnailPath);
  }

  @override
  Widget buildEntry(BuildContext context) => JigsawGallery(module: this);

  @override
  Future<FreePlayProgress> summarize() async {
    final saved = await shell.savedSessions(id);
    if (saved.isEmpty) {
      return const FreePlayProgress(
        sessionCount: 0,
        subtitle: 'No puzzles yet',
        fraction: 0,
      );
    }
    return FreePlayProgress(
      sessionCount: saved.length,
      subtitle: '${saved.length} puzzle${saved.length == 1 ? '' : 's'} '
          'in progress',
      fraction: null,
    );
  }

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      JigsawBoardHost(module: this, session: session);

  @override
  Map<String, dynamic> serialize(GameSession session) =>
      (session.boardState as JigsawState).toJson();

  @override
  GameSession deserialize(Map<String, dynamic> json) =>
      GameSession.fromIdentityJson(
        json,
        JigsawState.fromJson(json['board'] as Map<String, dynamic>),
      );

  /// §9: flashes the correct location of one piece. Implemented as actually
  /// placing it, because "here is where it goes" and then making the player
  /// drag it there is a worse experience than just doing it.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as JigsawState;
    if (s.isSolved) return null;

    for (final piece in s.pieces) {
      if (piece.placed) continue;
      s.dropOnBoard(piece.index, s.homeOf(piece.index));
      return HintResult(
        'Placed one piece for you',
        focus: piece.index,
      );
    }
    return null;
  }

  /// **Pieces never rotate.** There was a 'Rotate pieces' toggle here that
  /// nothing read — the geometry, the snapping and the tray all assume a piece
  /// sits the way it was cut. It is gone rather than implemented: on a phone,
  /// hunting for a piece you also have to turn is a different and much harder
  /// game than the one this is.
  @override
  bool isSolved(GameSession session) =>
      (session.boardState as JigsawState).isSolved;

  @override
  String get objective =>
      'Rebuild the picture from its pieces.';

  @override
  List<String> get howToPlay => const [
        'Pieces wait in the drawer along the bottom. Drag one onto the mat and let go.',
        'Dropped close to where it belongs, a piece clicks into place and stays. Dropped anywhere else it simply sits there until you move it again.',
        'Pieces never rotate. Every piece is already the right way up.',
        'Drag a piece back down onto the drawer to put it away again.',
        'Pinch to zoom in, and drag empty mat to move around once you are zoomed in.',
        'The puzzle is done when every piece is placed. Nothing is timing you.',
      ];

  @override
  List<String> get tips => const [
        'Edges first is the usual way in: the Edges filter shows only the pieces with a flat side.',
        'Preview cycles through the finished picture, then a faded version you can build on top of, then off.',
        'The drawer\'s pieces can be made larger if they are hard to make out.',
      ];

  @override
  List<GameSetting> get settings =>
      const [trayPieceSize, edgesFirst, snapTolerance];
}
