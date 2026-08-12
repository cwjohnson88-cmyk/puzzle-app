import 'dart:io';

import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/session/level_launcher.dart';
import '../../shell/theme/tokens.dart';
import '../../shell/ui/game_scaffold.dart';
import 'jigsaw_image.dart';
import 'pick_picture.dart';
import 'jigsaw_module.dart';

export 'jigsaw_board.dart' show JigsawBoardHost;

/// §11.3: saved puzzles with thumbnails and progress, plus "New puzzle".
class JigsawGallery extends StatefulWidget {
  final JigsawModule module;

  const JigsawGallery({super.key, required this.module});

  @override
  State<JigsawGallery> createState() => _JigsawGalleryState();
}

class _JigsawGalleryState extends State<JigsawGallery> {
  List<SavedSession> _saved = const [];
  bool _loading = true;

  JigsawModule get module => widget.module;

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
        const SnackBar(content: Text('That puzzle could not be reopened')),
      );
      await _refresh();
      return;
    }
    await _open(session);
  }

  Future<void> _delete(SavedSession saved) async {
    final session = await module.shell.restoreSession(module, saved.id);
    if (session != null) {
      final state = session.boardState as JigsawState;
      await JigsawImages.discard(state.imagePath, state.thumbnailPath);
    }
    await module.shell.discardSession(saved.id);
    await _refresh();
  }

  Future<void> _newPuzzle() async {
    final created = await Navigator.of(context).push<GameSession>(
      MaterialPageRoute(builder: (_) => JigsawSetup(module: module)),
    );
    if (created == null) return;
    await _open(created);
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _saved.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.extension_outlined,
                        size: 32, color: t.textDisabled),
                    const SizedBox(height: Space.md),
                    Text(
                      'Pick any picture and it becomes a jigsaw.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: t.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(Space.md),
              itemCount: _saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
              itemBuilder: (context, i) {
                final s = _saved[i];
                return _PuzzleCard(
                  saved: s,
                  tokens: t,
                  onTap: () => _resume(s),
                  onDelete: () => _delete(s),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newPuzzle,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('New puzzle'),
      ),
    );
  }
}

class _PuzzleCard extends StatelessWidget {
  final SavedSession saved;
  final PuzzleTokens tokens;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _PuzzleCard({
    required this.saved,
    required this.tokens,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final thumb = saved.thumbnailPath;
    return Material(
      color: tokens.surfaceRaised,
      borderRadius: Radii.mediumAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.mediumAll,
        child: Container(
          padding: const EdgeInsets.all(Space.sm),
          decoration: BoxDecoration(
            borderRadius: Radii.mediumAll,
            border: Border.all(color: tokens.gridLine),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: Radii.smallAll,
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: thumb != null && File(thumb).existsSync()
                      ? Image.file(File(thumb), fit: BoxFit.cover)
                      : Container(color: tokens.gridLine),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      saved.label ?? 'Puzzle',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Open for ${_hhmm(saved.elapsed)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: Icon(Icons.delete_outline, color: tokens.textSecondary),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _hhmm(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '${h}h ${m}m' : '${d.inMinutes}m';
  }
}

/// §11.4: image picker and piece count. No rotation toggle — see
/// [JigsawModule.settings].
class JigsawSetup extends StatefulWidget {
  final JigsawModule module;

  const JigsawSetup({super.key, required this.module});

  @override
  State<JigsawSetup> createState() => _JigsawSetupState();
}

class _JigsawSetupState extends State<JigsawSetup> {
  ImportedImage? _image;
  int _targetPieces = 48;
  bool _busy = false;
  String? _error;

  JigsawModule get module => widget.module;

  List<int> get _counts => JigsawModule.isLargeScreenPlatform
      ? JigsawModule.largeCounts
      : JigsawModule.phoneCounts;

  Future<void> _pick({required bool camera}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final path = camera
          ? await PickPicture.fromCamera()
          : await PickPicture.fromGallery();
      if (path == null) {
        // Backing out of the chooser is a decision, not a failure.
        if (mounted) setState(() => _busy = false);
        return;
      }
      final id = LevelLauncher.newSessionId('jigsaw');
      final imported = await JigsawImages.import(
        path,
        id: id,
        desktop: JigsawModule.isLargeScreenPlatform,
      );
      if (!camera) await PickPicture.discardScratch(path);
      if (!mounted) return;
      setState(() {
        _image = imported;
        _busy = false;
        if (imported == null) _error = 'That file could not be read as an image';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$e';
      });
    }
  }

  ({int rows, int cols})? get _grid {
    final image = _image;
    if (image == null) return null;
    return JigsawCut.gridFor(image.aspect, _targetPieces);
  }

  Future<void> _create() async {
    final image = _image;
    final grid = _grid;
    if (image == null || grid == null) return;

    final sessionId = LevelLauncher.newSessionId('jigsaw');
    // The board is sized in image pixels; the board widget scales it to fit,
    // so a saved puzzle reopens identically on a different screen.
    final board = Size(image.width.toDouble(), image.height.toDouble());

    final state = JigsawState.fresh(
      imagePath: image.imagePath,
      thumbnailPath: image.thumbnailPath,
      imageWidth: image.width,
      imageHeight: image.height,
      cut: JigsawCut.fromSeed(
        sessionId.hashCode & 0x7FFFFFFF,
        grid.rows,
        grid.cols,
      ),
      boardSize: board,
    )..edgesOnly =
        module.shell.settingValue<bool>(module.id, JigsawModule.edgesFirst);

    final session = GameSession(
      sessionId: sessionId,
      gameId: module.id,
      generatorVersion: module.generatorVersion,
      boardState: state,
      label: '${grid.rows * grid.cols} pieces',
      thumbnailPath: image.thumbnailPath,
    );
    await module.shell.persist(module, session);
    if (mounted) Navigator.of(context).pop(session);
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final grid = _grid;

    return Scaffold(
      appBar: AppBar(title: const Text('New puzzle')),
      body: ListView(
        padding: const EdgeInsets.all(Space.md),
        children: [
          if (_image != null)
            ClipRRect(
              borderRadius: Radii.mediumAll,
              child: AspectRatio(
                aspectRatio: _image!.aspect,
                child: Image.file(File(_image!.imagePath), fit: BoxFit.cover),
              ),
            )
          else
            Container(
              height: 180,
              decoration: BoxDecoration(
                color: t.surfaceRaised,
                borderRadius: Radii.mediumAll,
                border: Border.all(color: t.gridLine),
              ),
              child: Center(
                child: _busy
                    ? const CircularProgressIndicator()
                    : Text(
                        'No picture chosen yet',
                        style: TextStyle(color: t.textSecondary),
                      ),
              ),
            ),
          const SizedBox(height: Space.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pick(camera: false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Choose a picture'),
                ),
              ),
              const SizedBox(width: Space.sm),
              OutlinedButton(
                onPressed: _busy ? null : () => _pick(camera: true),
                child: const Icon(Icons.photo_camera_outlined),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: Space.sm),
            Text(_error!, style: TextStyle(color: t.error, fontSize: 12)),
          ],
          const SizedBox(height: Space.lg),
          Text('Pieces', style: TextStyle(color: t.textSecondary)),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final count in _counts)
                ChoiceChip(
                  label: Text('$count'),
                  selected: _targetPieces == count,
                  onSelected: (_) => setState(() => _targetPieces = count),
                ),
            ],
          ),
          if (grid != null) ...[
            const SizedBox(height: Space.md),
            Text(
              // §8: show the true count, not the label.
              'This picture cuts into ${grid.cols} x ${grid.rows} '
              '= ${grid.rows * grid.cols} pieces.',
              style: TextStyle(color: t.textPrimary),
            ),
          ],
          const SizedBox(height: Space.xl),
          FilledButton(
            onPressed: _image == null || _busy ? null : _create,
            child: const Text('Start'),
          ),
          const SizedBox(height: Space.md),
          Text(
            'Pictures are copied into the app and stripped of location data. '
            'Nothing is uploaded anywhere.',
            style: TextStyle(fontSize: 12, color: t.textDisabled),
          ),
        ],
      ),
    );
  }
}
