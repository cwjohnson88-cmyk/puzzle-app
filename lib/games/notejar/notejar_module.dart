import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import 'notejar_board.dart';
import 'notejar_gallery.dart';

/// TEST FIXTURE — no longer a shipped game.
///
/// Removed from the registry once Jigsaw's real counterpart landed, as §12
/// requires, but kept because test/db_test.dart exercises the whole shell
/// against it: it is orders of magnitude cheaper than driving Sudoku or
/// Jigsaw, and it has no assets or images to set up.
///
/// Originally: Phase 1 stub (§12). A trivial [FreePlayModule] holding several concurrent
/// sessions, which proves the free-play path before Jigsaw is written — the
/// whole point of splitting the module contract.
///
/// Delete this module once Jigsaw ships.
class NoteJarModule extends FreePlayModule {
  static const int version = 1;

  @override
  String get id => 'notejar';

  @override
  String get displayName => 'Note Jar';

  @override
  IconData get icon => Icons.sticky_note_2_outlined;

  @override
  int get generatorVersion => version;

  /// The reason this stub exists.
  @override
  bool get supportsConcurrentSessions => true;

  @override
  Widget buildEntry(BuildContext context) => NoteJarGallery(module: this);

  @override
  Future<FreePlayProgress> summarize() async {
    final saved = await shell.savedSessions(id);
    return FreePlayProgress(
      sessionCount: saved.length,
      subtitle: saved.isEmpty
          ? 'No notes yet'
          : '${saved.length} note${saved.length == 1 ? '' : 's'} open',
      fraction: saved.isEmpty ? 0 : 1,
    );
  }

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      NoteJarBoard(module: this, session: session);

  @override
  Map<String, dynamic> serialize(GameSession session) =>
      {'text': (session.boardState as NoteState).text};

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    return GameSession.fromIdentityJson(
      json,
      NoteState(board['text'] as String? ?? ''),
    );
  }

  @override
  HintResult? applyHint(GameSession session) {
    final state = session.boardState as NoteState;
    if (state.text.trim().isNotEmpty) return null;
    state.text = 'Once upon a time…';
    return const HintResult('Gave you an opening line');
  }

  @override
  List<GameSetting> get settings => const [
        GameSetting(
          key: 'monospace',
          label: 'Monospace text',
          type: SettingType.toggle,
          defaultValue: false,
        ),
      ];
}

class NoteState {
  String text;

  NoteState(this.text);
}
