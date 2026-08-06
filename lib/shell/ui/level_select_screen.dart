import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../app.dart';
import '../progression/ladder.dart';
import '../registry/game_module.dart';
import '../session/level_launcher.dart';
import '../theme/tokens.dart';
import 'game_scaffold.dart';

/// §11.2: tier tabs, grid of numbered levels with lock/complete/skip/star
/// state. Ladder games only.
///
/// VISUAL_BAR §4.1 governs the look. The header — bar, tabs and tier line — is
/// one contiguous slab of the game's [GameIdentity.field] colour, so the world
/// changes colour when you walk into a game and nothing else has to say which
/// one you are in.
///
/// The grid below it is made of that same colour, at three strengths. §4.1.6
/// distinguishes the level states BY FILL, and the mistake worth not repeating
/// is reading "fill" as "fill only the finished ones": with unlock strictly
/// sequential, fifty-nine of sixty cells are locked, so leaving those as
/// hairline outlines on bare `surface` put the game's colour in the top 17% of
/// the screen and made the other 83% a disabled numeric keypad. Every cell now
/// carries a tint of the field ([_CellPalette]); how much colour a cell gets is
/// the state, and the page never shows through.
class LevelSelectScreen extends StatefulWidget {
  final LadderModule module;

  const LevelSelectScreen({super.key, required this.module});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  /// Which tier the line above the grid is describing. Tracked separately from
  /// `_tabs.index` because a TabController notifies on every frame of a swipe,
  /// and rebuilding a 240-cell grid sixty times a second to move one caption is
  /// not a trade worth making.
  int _tierIndex = 0;
  Map<TierId, bool> _unlocked = const {};
  Map<TierId, List<LevelProgress>> _levels = const {};
  bool _loading = true;
  String? _error;

  LadderModule get module => widget.module;

  GameIdentity get identity => GameIdentities.byId(module.id);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: module.tiers.length, vsync: this);
    // The tier line above the grid belongs to whichever tab is showing, and it
    // lives outside the TabBarView so the coloured header stays one block.
    _tabs.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!mounted || _tabs.index == _tierIndex) return;
    setState(() => _tierIndex = _tabs.index);
  }

  Future<void> _refresh() async {
    final services = ServicesScope.of(context);
    try {
      final unlocked = await services.unlock.tierUnlocks(module);
      final levels = <TierId, List<LevelProgress>>{};
      for (final tier in module.tiers) {
        levels[tier.id] = await services.unlock.levelStates(module, tier.id);
      }
      if (!mounted) return;
      setState(() {
        _unlocked = unlocked;
        _levels = levels;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _play(TierId tier, int levelIndex) async {
    final services = ServicesScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    late final LaunchedLevel launched;
    try {
      launched = await LevelLauncher(services).launch(module, tier, levelIndex);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
      return;
    }

    if (launched.discardedForVersion) {
      messenger.showSnackBar(
        const SnackBar(content: Text('This puzzle was updated')),
      );
    }

    final action = await navigator.push<CompletionAction>(MaterialPageRoute(
      builder: (_) => PlayScreen(
        module: module,
        session: launched.session,
        par: launched.par,
      ),
    ));
    if (!mounted) return;
    await _refresh();
    if (!mounted) return;

    switch (action) {
      case CompletionAction.replay:
        await _play(tier, levelIndex);
      case CompletionAction.next:
        final levels = _levels[tier] ?? const [];
        final next = levelIndex + 1;
        // The last level of a tier has no "next"; stopping at level select is
        // the right place to land, since the following tier may have just
        // unlocked.
        if (next < levels.length && levels[next].isPlayable) {
          await _play(tier, next);
        }
      case CompletionAction.back:
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = identity;
    final current = module.tiers[_tierIndex.clamp(0, module.tiers.length - 1)];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: id.field,
        foregroundColor: id.onField,
        // Gold and Cyan are light fields and need dark status-bar glyphs; the
        // other five need light ones.
        systemOverlayStyle: id.isLightField
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        title: Text(
          module.displayName,
          style: Type.tileTitle.copyWith(color: id.onField),
        ),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: module.tiers.length > 3,
          // Selection is carried by weight and by the indicator, never by a
          // washed-out label: every tab label sits at full contrast on the
          // field (§5.4).
          labelColor: id.onField,
          unselectedLabelColor: id.onField,
          labelStyle: Type.tileNumber.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: Type.tileNumber.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w400,
          ),
          indicatorColor: id.onField,
          indicatorWeight: Strokes.boundary,
          indicatorSize: TabBarIndicatorSize.label,
          // The field itself, so the bar and the tier line below it read as one
          // slab rather than two stacked strips.
          dividerColor: id.field,
          overlayColor: WidgetStatePropertyAll(
            Color.lerp(id.field, id.onField, _LevelSelectScreenState._pressMix),
          ),
          tabs: [
            for (final tier in module.tiers)
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_unlocked[tier.id] == false) ...[
                      Icon(Icons.lock_outline, size: 13, color: id.onField),
                      const SizedBox(width: Space.xs),
                    ],
                    Text(tier.label),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: _error != null
          ? _ErrorPane(message: _error!)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TierLine(
                  identity: id,
                  levelCount: current.levelCount,
                  levels: _levels[current.id] ?? const [],
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : TabBarView(
                          controller: _tabs,
                          children: [
                            for (final tier in module.tiers)
                              _TierPane(
                                tier: tier,
                                identity: id,
                                unlocked: _unlocked[tier.id] ?? false,
                                levels: _levels[tier.id] ?? const [],
                                previousLabel: _previousLabel(tier.id),
                                onPlay: (i) => _play(tier.id, i),
                              ),
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  String _previousLabel(TierId tier) {
    final i = module.tiers.indexWhere((t) => t.id == tier);
    return i <= 0 ? '' : module.tiers[i - 1].label;
  }

  /// How far a pressed surface travels from [GameIdentity.field] toward its own
  /// ink. Shared by the tab overlay and the completed-level cells so one press
  /// looks like another.
  static const double _pressMix = 0.14;
}

/// The one line of substance above the grid, drawn on the field so the header
/// stays a single colour block.
///
/// Both figures are local facts about this player's own play (§5.3): how many
/// levels of this tier are finished, and how many stars that earned. No
/// countdown, no date, no streak, no comparison to anybody.
class _TierLine extends StatelessWidget {
  final GameIdentity identity;
  final int levelCount;
  final List<LevelProgress> levels;

  const _TierLine({
    required this.identity,
    required this.levelCount,
    required this.levels,
  });

  @override
  Widget build(BuildContext context) {
    final solved =
        levels.where((l) => l.status == LevelStatus.completed).length;
    final stars = levels.fold<int>(0, (sum, l) => sum + l.stars);

    return Container(
      color: identity.field,
      padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.sm),
      child: Row(
        children: [
          Text(
            '$solved of $levelCount solved',
            style: Type.tileNumber.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: identity.onField,
            ),
          ),
          const Spacer(),
          _Star(size: 12, color: identity.onField, filled: stars > 0),
          const SizedBox(width: Space.xs),
          Text(
            // Never the bare string '1' — the level grid below is full of bare
            // numbers and the two must not be confusable.
            stars == 1 ? '1 star' : '$stars stars',
            style: Type.tileNumber.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: identity.onField,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierPane extends StatelessWidget {
  final Tier tier;
  final GameIdentity identity;
  final bool unlocked;
  final List<LevelProgress> levels;
  final String previousLabel;
  final ValueChanged<int> onPlay;

  const _TierPane({
    required this.tier,
    required this.identity,
    required this.unlocked,
    required this.levels,
    required this.previousLabel,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    if (!unlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 32, color: t.textDisabled),
              const SizedBox(height: Space.md),
              Text(
                'Reach 60% of $previousLabel to unlock ${tier.label}.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textSecondary),
              ),
              const SizedBox(height: Space.xs),
              Text(
                'Skipped levels count too, at half weight.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: t.textDisabled),
              ),
            ],
          ),
        ),
      );
    }

    // Resolved once for the whole grid rather than per cell: a cell rebuilds on
    // every press frame, and solving the tint sixty times a frame to arrive at
    // the same four colours is work nobody asked for.
    final palette =
        _CellPalette.resolve(t, identity, Theme.of(context).brightness);

    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        Space.md,
        Space.md,
        Space.md,
        Space.md + MediaQuery.of(context).padding.bottom,
      ),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 84,
        mainAxisSpacing: Space.sm,
        crossAxisSpacing: Space.sm,
        childAspectRatio: 0.95,
      ),
      itemCount: levels.length,
      itemBuilder: (context, i) => _LevelCell(
        level: levels[i],
        identity: identity,
        palette: palette,
        onTap: levels[i].isPlayable ? () => onPlay(i) : null,
      ),
    );
  }
}

/// The four level-state fills, resolved once per grid.
///
/// The grid is roughly 80% of this screen, so whatever the grid is made of is
/// what the screen looks like. Outlining every cell on bare `surface` left the
/// game's colour quarantined in the header and the body reading as a disabled
/// numeric keypad, which is precisely what §4.1.6 means by distinguishing the
/// states BY FILL: every cell is made of the game's colour, and how much of it
/// each cell gets is the state.
///
/// [tint] is SOLVED for, not eyeballed. The seven fields run from Gold at
/// luminance 0.54 down to Kakuro green at 0.16, and one fixed mix ratio lands
/// anywhere between 1.08:1 and 1.31:1 against the page depending on which game
/// you happened to open. Solving pins every game's grid to the same strength,
/// which is the only way "the tint is a whisper" survives a palette swap.
@immutable
class _CellPalette {
  /// Under a locked or an available cell. A whisper of the game's colour.
  final Color tint;

  /// Under a skipped cell. A level you have been to holds more of the game's
  /// colour than one you have not, which is what puts skipped between locked
  /// and completed on the same one-colour scale — no neutral ring needed, and
  /// `gridLineStrong` only managed 2.85:1 on the tint anyway.
  final Color tintPlayed;

  /// Any tinted cell, pressed. Solved like the others, so the press step is the
  /// same size in every game rather than a fixed mix that barely moves on a
  /// pale field.
  final Color tintPressed;

  /// A finished cell: the field at full strength, the loud end of the scale.
  final Color field;
  final Color fieldPressed;

  /// The ring around the one cell you can actually play.
  final Color ink;

  const _CellPalette({
    required this.tint,
    required this.tintPlayed,
    required this.tintPressed,
    required this.field,
    required this.fieldPressed,
    required this.ink,
  });

  /// Where the resting tint lands against the page. 1.10-1.18:1 is the band —
  /// low enough that a w700 numeral on top of it still clears AA by a mile,
  /// high enough that sixty of them read as a coloured grid instead of white.
  static const double _restContrast = 1.14;

  /// One step up, for a level you have already been to.
  static const double _playedContrast = 1.34;

  /// Under a thumb. Unmistakable against both of the resting steps, and still
  /// nowhere near a finished cell's full field.
  static const double _pressContrast = 1.60;

  factory _CellPalette.resolve(
    PuzzleTokens t,
    GameIdentity id,
    Brightness brightness,
  ) =>
      _CellPalette(
        tint: _toward(t.surface, id.field, _restContrast),
        tintPlayed: _toward(t.surface, id.field, _playedContrast),
        tintPressed: _toward(t.surface, id.field, _pressContrast),
        field: id.field,
        fieldPressed: Color.lerp(
          id.field,
          id.onField,
          _LevelSelectScreenState._pressMix,
        )!,
        ink: id.ink(brightness),
      );

  /// The mix of [field] into [page] that lands at [target] contrast against
  /// [page].
  ///
  /// Contrast is monotonic in the mix here — every game field is darker than
  /// the light page and lighter than the dark one — so bisection is exact, and
  /// twelve steps pin the mix far below a 1/255 change in any channel. If a
  /// field could not reach [target] the loop simply returns the field itself
  /// rather than overshooting.
  static Color _toward(Color page, Color field, double target) {
    var lo = 0.0;
    var hi = 1.0;
    for (var i = 0; i < 12; i++) {
      final mid = (lo + hi) / 2;
      if (_contrast(Color.lerp(page, field, mid)!, page) < target) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return Color.lerp(page, field, hi)!;
  }

  /// WCAG 2.x relative-luminance contrast, the same formula every ratio in
  /// VISUAL_BAR §2 was computed with.
  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }
}

/// One level.
///
/// §4.1.6: the four states are told apart by FILL, not by a badge stuck on top.
/// The scale runs quiet to loud in the game's own colour — locked is a bare
/// tint, available is that same tint with the game's ink ringed around it,
/// completed is the field at full strength. Nothing in the grid is neutral and
/// nothing is drawn in `textDisabled`, whose 3.68:1 sat squarely in the band
/// §5.4 rejects.
///
/// Skipped keeps its redo mark because "you chose to pass this one" is not a
/// progress state the fill vocabulary can express, and losing it would make a
/// skipped level indistinguishable from an untouched one.
class _LevelCell extends StatefulWidget {
  final LevelProgress level;
  final GameIdentity identity;
  final _CellPalette palette;
  final VoidCallback? onTap;

  const _LevelCell({
    required this.level,
    required this.identity,
    required this.palette,
    required this.onTap,
  });

  @override
  State<_LevelCell> createState() => _LevelCellState();
}

class _LevelCellState extends State<_LevelCell> {
  bool _down = false;

  void _setDown(bool value) {
    if (_down == value || widget.onTap == null) return;
    setState(() => _down = value);
  }

  /// The level numeral.
  ///
  /// Pushed well past `Type.tileNumber`'s 16/w600, because across a sixty-cell
  /// grid the number IS the content and the grid is most of the screen. Stays
  /// tabular (§4.1.10) so the digits do not jitter between states.
  static final TextStyle _numeral =
      Type.tileNumber.copyWith(fontSize: 22, fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final id = widget.identity;
    final p = widget.palette;
    final level = widget.level;
    final done = level.status == LevelStatus.completed;

    // Quiet to loud, all of it in the game's own colour. The available cell is
    // the only ring on the whole grid, which is what makes "play this one next"
    // findable among sixty without a badge, an arrow or an animation. There is
    // therefore one border weight or no border at all — §4.33's three-weight
    // ladder is a BOARD rule about teaching a ruleset from line weights, and
    // there is no ruleset here.
    final (Color fill, Color? border, Color text, FontWeight w) =
        switch (level.status) {
      LevelStatus.locked => (p.tint, null, t.textSecondary, FontWeight.w600),
      LevelStatus.unlocked => (p.tint, p.ink, t.textPrimary, FontWeight.w700),
      LevelStatus.completed => (
          p.field,
          p.field,
          id.onField,
          FontWeight.w700,
        ),
      LevelStatus.skipped => (
          p.tintPlayed,
          null,
          t.textSecondary,
          FontWeight.w600,
        ),
    };

    // Press is a fill change and nothing else: no scale, no elevation, no
    // Material ripple (§4.29, §5.1). A finished cell darkens toward its own
    // ink; every other cell deepens its own tint, so the press stays inside the
    // game's colour rather than falling back to a neutral grey wash.
    final pressed = done ? p.fieldPressed : p.tintPressed;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setDown(true),
      onTapUp: (_) => _setDown(false),
      onTapCancel: () => _setDown(false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: Motion.at(context, Motion.press),
        curve: Motion.standard,
        decoration: BoxDecoration(
          color: _down ? pressed : fill,
          borderRadius: Radii.mediumAll,
          border: border == null
              ? null
              : Border.all(color: border, width: Strokes.rule),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${level.levelIndex + 1}',
              style: _numeral.copyWith(color: text, fontWeight: w),
            ),
            if (done) ...[
              const SizedBox(height: 2),
              // §4.1.7: never amber-for-everyone. On a solid field the only ink
              // that clears 4.5:1 is `onField`, which is this game's identity
              // ink for exactly this surface.
              _StarStrip(
                stars: level.stars,
                size: 9,
                on: id.onField,
                off: id.onFieldMuted,
              ),
            ] else if (level.status == LevelStatus.skipped) ...[
              const SizedBox(height: 2),
              Icon(Icons.redo, size: 12, color: t.textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}

/// Three stars, hand-drawn.
///
/// Painted rather than pulled from the icon set so the earned and unearned
/// states are the same shape at the same optical weight — a filled Material
/// star next to an outlined one changes silhouette as well as colour, which
/// reads as two different marks at 9 dp.
class _StarStrip extends StatelessWidget {
  final int stars;
  final double size;
  final Color on;
  final Color off;

  const _StarStrip({
    required this.stars,
    required this.size,
    required this.on,
    required this.off,
  });

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.only(right: i == 2 ? 0 : 1),
              child: _Star(size: size, color: i < stars ? on : off, filled: true),
            ),
        ],
      );
}

class _Star extends StatelessWidget {
  final double size;
  final Color color;
  final bool filled;

  const _Star({required this.size, required this.color, required this.filled});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _StarPainter(color: color, filled: filled)),
      );
}

class _StarPainter extends CustomPainter {
  final Color color;
  final bool filled;

  const _StarPainter({required this.color, required this.filled});

  /// A five-point star with a fairly fat waist — a thin-waisted star turns to
  /// mush below about 10 dp, which is exactly the size level select needs.
  static const double _innerRatio = 0.47;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final centre = Offset(size.width / 2, size.height / 2);
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r : r * _innerRatio;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final p = centre +
          Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();

    final paint = Paint()..color = color;
    if (filled) {
      paint.style = PaintingStyle.fill;
    } else {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.12
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.color != color || old.filled != filled;
}

class _ErrorPane extends StatelessWidget {
  final String message;

  const _ErrorPane({required this.message});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: t.error, size: 28),
            const SizedBox(height: Space.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
