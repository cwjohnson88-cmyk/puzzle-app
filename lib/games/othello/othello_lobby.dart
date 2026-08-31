import 'dart:convert';

import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'othello_colours.dart';
import 'othello_match.dart';
import 'othello_module.dart';

/// The Othello entry screen: pass-and-play or a ladder of computer opponents,
/// plus the colour choices. Same shape as the Connect Four lobby.
class OthelloLobby extends StatefulWidget {
  final OthelloModule module;

  const OthelloLobby({super.key, required this.module});

  @override
  State<OthelloLobby> createState() => _OthelloLobbyState();
}

class _OthelloLobbyState extends State<OthelloLobby> {
  OthelloModule get _module => widget.module;

  bool _resumeChecked = false;
  bool _pendingResume = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Go straight back into a game left in progress rather than making the
    // player pick a mode again. Backing out lands on the normal lobby.
    if (_resumeChecked) return;
    _resumeChecked = true;
    final saved = _module.loadSavedMatch();
    if (saved == null) return;
    final data = jsonDecode(saved) as Map<String, dynamic>;
    setState(() => _pendingResume = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resume(data));
  }

  Future<void> _resume(Map<String, dynamic> data) async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OthelloMatch(
          module: _module,
          mode: OthelloMode.values[(data['mode'] as int?) ?? 0],
          aiLevel: (data['ai'] as int?) ?? 1,
          resumeState: data,
        ),
      ),
    );
    if (mounted) setState(() => _pendingResume = false);
  }

  Future<void> _play(OthelloMode mode, {int level = 1}) async {
    // Starting a fresh game replaces any in-progress one.
    await _module.clearSavedMatch();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OthelloMatch(module: _module, mode: mode, aiLevel: level),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // While a resume is queued, show nothing rather than flash the lobby.
    if (_pendingResume) return const SizedBox.shrink();

    final t = PuzzleTokens.of(context);
    final id = GameIdentities.byId(_module.id);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(Space.md),
          child: ConstrainedBox(
            constraints:
                BoxConstraints(minHeight: constraints.maxHeight - Space.md * 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _twoPlayerCard(t, id),
                const SizedBox(height: Space.xl),
                Text('Play the computer',
                    style: Type.tileTitle.copyWith(color: t.textPrimary)),
                const SizedBox(height: Space.sm),
                Text('Beat a level to unlock the next.',
                    style: Type.statLabel.copyWith(color: t.textSecondary)),
                const SizedBox(height: Space.md),
                _levelLadder(t, id),
                const SizedBox(height: Space.xl),
                _coloursRow(t),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _twoPlayerCard(PuzzleTokens t, GameIdentity id) {
    return Material(
      color: id.field,
      borderRadius: Radii.chromeLargeAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _play(OthelloMode.pass),
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Row(
            children: [
              Icon(Icons.people_alt_rounded, color: id.onField, size: 40),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Two players',
                        style: Type.tileTitle.copyWith(color: id.onField)),
                    const SizedBox(height: Space.xs),
                    Text('Pass the phone back and forth.',
                        style: Type.tileNumber.copyWith(
                            color: id.onField,
                            fontWeight: FontWeight.w500,
                            fontSize: 13)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: id.onField),
            ],
          ),
        ),
      ),
    );
  }

  Widget _levelLadder(PuzzleTokens t, GameIdentity id) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: Space.sm,
      crossAxisSpacing: Space.sm,
      childAspectRatio: 0.82,
      children: [
        for (var level = 1; level <= OthelloModule.levelCount; level++)
          _LevelTile(
            level: level,
            name: OthelloModule.levelName(level),
            cleared: _module.isLevelCleared(level),
            unlocked: _module.isLevelUnlocked(level),
            identity: id,
            tokens: t,
            onTap: _module.isLevelUnlocked(level)
                ? () => _play(OthelloMode.ai, level: level)
                : null,
          ),
      ],
    );
  }

  Widget _coloursRow(PuzzleTokens t) {
    Color felt() => OthelloModule.feltColourByName(
          _module.shell
              .settingValue<String>(_module.id, OthelloModule.feltColour),
        ).color;
    Color disc(GameSetting s) => OthelloModule.discColourByName(
          _module.shell.settingValue<String>(_module.id, s),
        ).color;

    return Material(
      color: t.surfaceRaised,
      borderRadius: Radii.chromeMediumAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _openColours,
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Row(
            children: [
              Icon(Icons.palette_outlined, color: t.textSecondary),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text('Board & discs',
                    style: Type.tileNumber.copyWith(color: t.textPrimary)),
              ),
              _dot(felt()),
              const SizedBox(width: Space.xs),
              _dot(disc(OthelloModule.discOne)),
              const SizedBox(width: Space.xs),
              _dot(disc(OthelloModule.discTwo)),
              const SizedBox(width: Space.sm),
              Icon(Icons.chevron_right_rounded, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(Color c) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          // Rim so a pale disc (Ivory) reads on the light row.
          border: Border.all(
              color: Color.alphaBlend(const Color(0x59000000), c), width: 1.5),
        ),
      );

  Future<void> _openColours() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: OthelloColourPicker(
            module: _module,
            aiLabels: false,
            onChanged: () => setState(() {}),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}

class _LevelTile extends StatelessWidget {
  final int level;
  final String name;
  final bool cleared;
  final bool unlocked;
  final GameIdentity identity;
  final PuzzleTokens tokens;
  final VoidCallback? onTap;

  const _LevelTile({
    required this.level,
    required this.name,
    required this.cleared,
    required this.unlocked,
    required this.identity,
    required this.tokens,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = unlocked ? identity.field : tokens.surfaceRaised;
    final ink = unlocked ? identity.onField : tokens.textSecondary;
    // The small tier name is the dimmest thing on a locked tile; lift it a step
    // so the word is as legible as the number, especially in dark theme.
    final nameInk = unlocked
        ? ink
        : Color.lerp(tokens.textSecondary, tokens.textPrimary, 0.45)!;

    return Material(
      color: bg,
      borderRadius: Radii.chromeMediumAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$level',
                      style: Type.statValue.copyWith(color: ink, fontSize: 30)),
                  const SizedBox(height: 2),
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.statLabel.copyWith(color: nameInk)),
                ],
              ),
            ),
            if (cleared)
              Positioned(
                top: 4,
                right: 4,
                child:
                    Icon(Icons.check_circle, size: 16, color: identity.onField),
              ),
            if (!unlocked)
              Positioned(
                top: 4,
                right: 4,
                child: Icon(Icons.lock_outline,
                    size: 15, color: tokens.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}
