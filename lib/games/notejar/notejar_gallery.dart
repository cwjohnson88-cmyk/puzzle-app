import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/session/level_launcher.dart';
import '../../shell/theme/tokens.dart';
import '../../shell/ui/game_scaffold.dart';
import '../../shell/ui/widgets/indicators.dart';
import 'notejar_module.dart';

/// Stands in for the Jigsaw gallery (§11.3): saved sessions with progress,
/// plus "New". Several may be open at once.
class NoteJarGallery extends StatefulWidget {
  final NoteJarModule module;

  const NoteJarGallery({super.key, required this.module});

  @override
  State<NoteJarGallery> createState() => _NoteJarGalleryState();
}

class _NoteJarGalleryState extends State<NoteJarGallery> {
  List<SavedSession> _saved = const [];
  bool _loading = true;

  NoteJarModule get module => widget.module;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final saved = await module.shell.savedSessions(module.id);
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _loading = false;
    });
  }

  Future<void> _newNote() async {
    final session = GameSession(
      sessionId: LevelLauncher.newSessionId(module.id),
      gameId: module.id,
      generatorVersion: module.generatorVersion,
      boardState: NoteState(''),
      label: 'Note ${_saved.length + 1}',
    );
    await module.shell.persist(module, session);
    await _open(session);
  }

  Future<void> _open(GameSession session) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayScreen(module: module, session: session),
    ));
    if (mounted) await _refresh();
  }

  Future<void> _resume(SavedSession saved) async {
    final session = await module.shell.restoreSession(module, saved.id);
    if (!mounted) return;
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That note could not be reopened')),
      );
      await _refresh();
      return;
    }
    await _open(session);
  }

  Future<void> _delete(SavedSession saved) async {
    await module.shell.discardSession(saved.id);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _saved.isEmpty
          ? Center(
              child: Text(
                'No notes yet',
                style: TextStyle(color: t.textSecondary),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(Space.md),
              itemCount: _saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
              itemBuilder: (context, i) {
                final s = _saved[i];
                return Material(
                  color: t.surfaceRaised,
                  borderRadius: Radii.mediumAll,
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: Radii.mediumAll,
                      side: BorderSide(color: t.gridLine),
                    ),
                    title: Text(s.label ?? s.id),
                    subtitle: Text('Open for ${TimerLabel.format(s.elapsed)}'),
                    trailing: IconButton(
                      icon: Icon(Icons.delete_outline, color: t.textSecondary),
                      onPressed: () => _delete(s),
                    ),
                    onTap: () => _resume(s),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newNote,
        icon: const Icon(Icons.add),
        label: const Text('New note'),
      ),
    );
  }
}
