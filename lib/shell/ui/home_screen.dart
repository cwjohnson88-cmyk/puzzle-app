import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../app.dart';
import '../registry/game_module.dart';
import '../registry/registry.dart';
import '../theme/tokens.dart';
import 'level_select_screen.dart';
import 'settings_screen.dart';

/// §11.1: a grid of game tiles. No hero art, no news feed, no daily-challenge
/// banner.
///
/// VISUAL_BAR §4.1 governs how it looks. The short version: this surface is
/// CHROME, so it gets the loud treatment. Every tile is a flat slab of its
/// game's [GameIdentity.field] colour (§4.1.1) with no gradient anywhere
/// (§4.1.2), the title is the largest thing on the screen (§4.1.3), and the
/// per-game mark is drawn from that game's own board geometry rather than
/// lifted from an icon set (§4.1.5).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  /// Bumped after returning from a game so every tile refetches its progress.
  int _revision = 0;

  /// Tiles arrive one after another on first paint. The stagger is deliberately
  /// short — seven tiles at [Motion.enter] each would take most of a second,
  /// and §5.5 asks of every animation whether it survives the hundredth launch.
  ///
  /// This belongs in `Motion` in spirit; it is local because this round's file
  /// split does not let this surface add a field to `tokens.dart`.
  static const Duration _tileStagger = Duration(milliseconds: 45);

  /// How far a tile rises into place. One value, so nothing reflows.
  static const double _tileRise = 12;

  late final AnimationController _intro;
  late final List<CurvedAnimation> _tileIntros;
  bool _introStarted = false;

  @override
  void initState() {
    super.initState();
    final total = _tileStagger * (installedModules.length - 1) + Motion.enter;
    _intro = AnimationController(vsync: this, duration: total);

    final totalMs = total.inMilliseconds;
    _tileIntros = [
      for (var i = 0; i < installedModules.length; i++)
        CurvedAnimation(
          parent: _intro,
          curve: Interval(
            ((_tileStagger.inMilliseconds * i) / totalMs).clamp(0.0, 1.0),
            ((_tileStagger.inMilliseconds * i + Motion.enter.inMilliseconds) /
                    totalMs)
                .clamp(0.0, 1.0),
            curve: Motion.enterC,
          ),
        ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // §3.5.1: under reduce motion the controller is never run — it is parked at
    // its end state before first paint, so the screenshot is identical to a
    // settled full-motion one.
    if (Motion.reduced(context)) {
      _intro.value = 1;
      return;
    }
    if (!_introStarted) {
      _introStarted = true;
      _intro.forward();
    }
  }

  @override
  void dispose() {
    for (final a in _tileIntros) {
      a.dispose();
    }
    _intro.dispose();
    super.dispose();
  }

  Future<void> _open(GameModule module) async {
    final Widget destination = switch (module) {
      LadderModule m => LevelSelectScreen(module: m),
      FreePlayModule m => _FreePlayHost(module: m),
      _ => const SizedBox.shrink(),
    };
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => destination),
    );
    if (mounted) setState(() => _revision++);
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    if (mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Home has no AppBar, so nothing else claims the status bar. Without this
      // the bar keeps whatever style the coloured level-select bar last set and
      // the clock disappears against white on the way back.
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: t.surface,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HomeHeader(
                key: ValueKey('home-header-$_revision'),
                onSettings: _openSettings,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = switch (constraints.maxWidth) {
                      > 1100 => 4,
                      > 760 => 3,
                      > 420 => 2,
                      _ => 1,
                    };
                    // A single column needs a much wider tile, or each one is
                    // over 200dp tall and a phone shows three games. Measured
                    // on a 360dp-wide handset, where the desktop ratio gave a
                    // screen and a half per game. §4.1.9 depends on it too:
                    // four games must be visible at 375 without scrolling.
                    final aspect = switch (columns) {
                      1 => 2.9,
                      2 => 1.35,
                      _ => 1.55,
                    };
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        Space.md,
                        0,
                        Space.md,
                        Space.md,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: Space.md,
                        crossAxisSpacing: Space.md,
                        childAspectRatio: aspect,
                      ),
                      itemCount: installedModules.length,
                      itemBuilder: (context, i) {
                        final module = installedModules[i];
                        return _GameTile(
                          key: ValueKey('${module.id}-$_revision'),
                          module: module,
                          identity: GameIdentities.byId(module.id),
                          intro: _tileIntros[i],
                          onTap: () => _open(module),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The title block. §4.1.3: the title is at least 34 logical px, weight >= 700,
/// and the largest thing on the screen — `good-sudoku/05.png` sets its mode
/// words at roughly 30% of screen width and keeps no cards behind them. We keep
/// tiles, but the type is pushed.
///
/// The line underneath is one local fact about the player's own play. It is not
/// a streak, not a goal, not a nudge, and it never mentions a date (§5.3).
class _HomeHeader extends StatefulWidget {
  final VoidCallback onSettings;

  const _HomeHeader({super.key, required this.onSettings});

  @override
  State<_HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<_HomeHeader> {
  Future<({int done, int total})>? _solved;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _solved ??= _count();
  }

  Future<({int done, int total})> _count() async {
    final services = ServicesScope.of(context);
    var done = 0;
    var total = 0;
    for (final module in installedModules.whereType<LadderModule>()) {
      final levels =
          module.tiers.fold<int>(0, (sum, tier) => sum + tier.levelCount);
      final fraction = await services.unlock.overallCompletion(module);
      done += (fraction * levels).round();
      total += levels;
    }
    return (done: done, total: total);
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.lg, Space.sm, Space.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Puzzles',
                  style: Type.display.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: Space.xs),
                FutureBuilder<({int done, int total})>(
                  future: _solved,
                  builder: (context, snap) {
                    final data = snap.data;
                    // A space, not an empty string, so the line reserves its
                    // height and the title never jumps when the count lands.
                    final label = data == null
                        ? ' '
                        : '${data.done} of ${data.total} levels solved';
                    return Text(
                      label,
                      style: Type.statLabel.copyWith(
                        color: t.textSecondary,
                        fontFeatures: Type.tabular,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            color: t.textSecondary,
            tooltip: 'Settings',
            onPressed: widget.onSettings,
          ),
        ],
      ),
    );
  }
}

/// One game, as a flat slab of its own identity colour.
///
/// §4.1.1: with the labels covered, the colour alone must name the game. §4.1.4:
/// every label sits directly on [GameIdentity.onField] — there is no scrim and
/// no translucent bar, and nothing on the tile is drawn at a reduced opacity
/// except [GameIdentity.onFieldMuted], which is used for the *unearned* half of
/// the progress tally and never for text.
class _GameTile extends StatefulWidget {
  final GameModule module;
  final GameIdentity identity;
  final Animation<double> intro;
  final VoidCallback onTap;

  const _GameTile({
    super.key,
    required this.module,
    required this.identity,
    required this.intro,
    required this.onTap,
  });

  @override
  State<_GameTile> createState() => _GameTileState();
}

class _GameTileState extends State<_GameTile> {
  /// How far the press state travels from [GameIdentity.field] toward its own
  /// ink. Derived from the two identity tokens rather than hardcoded, so a
  /// palette swap carries the press state with it.
  static const double _pressMix = 0.14;

  Future<({String subtitle, double? fraction})>? _summary;
  bool _down = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Fetched once per mount, and here rather than in initState because
    // ServicesScope is an InheritedWidget. The tile rebuilds on every press
    // frame, and a future rebuilt in build() would re-query the database each
    // time.
    _summary ??= _load();
  }

  Future<({String subtitle, double? fraction})> _load() async {
    final services = ServicesScope.of(context);
    final module = widget.module;
    if (module is LadderModule) {
      final fraction = await services.unlock.overallCompletion(module);
      final total =
          module.tiers.fold<int>(0, (sum, tier) => sum + tier.levelCount);
      final done = (fraction * total).round();
      return (subtitle: '$done of $total complete', fraction: fraction);
    }
    if (module is FreePlayModule) {
      final p = await module.summarize();
      return (subtitle: p.subtitle, fraction: p.fraction);
    }
    return (subtitle: '', fraction: null);
  }

  void _setDown(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.identity;
    final fill = _down ? Color.lerp(id.field, id.onField, _pressMix)! : id.field;

    final tile = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setDown(true),
      onTapUp: (_) => _setDown(false),
      onTapCancel: () => _setDown(false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        // §4.29's press rule, applied to chrome: a fill change only. No scale,
        // no elevation, no Material ripple.
        duration: Motion.at(context, Motion.press),
        curve: Motion.standard,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: Radii.chromeMediumAll,
        ),
        padding: const EdgeInsets.all(Space.md),
        child: LayoutBuilder(
          builder: (context, c) {
            // A one-column phone tile is a wide letterbox; two columns and up
            // are nearly square. Same parts, two arrangements. The threshold is
            // the stacked layout's own height: mark 44 + title + caption +
            // tally + gaps comes to about 106, so anything shorter has to put
            // the mark beside the text instead of above it.
            final wide = c.maxHeight < 112;
            return wide ? _wide(context) : _tall(context);
          },
        ),
      ),
    );

    return Semantics(
      button: true,
      label: widget.module.displayName,
      child: AnimatedBuilder(
        animation: widget.intro,
        builder: (context, child) {
          final v = widget.intro.value;
          if (v >= 1) return child!;
          return Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, (1 - v) * _HomeScreenState._tileRise),
              child: child,
            ),
          );
        },
        child: tile,
      ),
    );
  }

  Widget _wide(BuildContext context) => Row(
        children: [
          _GameMark(
            gameId: widget.module.id,
            size: 48,
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _text(context),
            ),
          ),
        ],
      );

  Widget _tall(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GameMark(
            gameId: widget.module.id,
            size: 44,
          ),
          const Spacer(),
          ..._text(context),
        ],
      );

  List<Widget> _text(BuildContext context) {
    final id = widget.identity;
    return [
      Text(
        widget.module.displayName,
        style: Type.tileTitle.copyWith(color: id.onField),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: Space.xs),
      FutureBuilder<({String subtitle, double? fraction})>(
        future: _summary,
        builder: (context, snap) {
          final data = snap.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data?.subtitle ?? ' ',
                // Subordinate by size and weight, never by opacity — a caption
                // at 30% alpha on a saturated field fails 4.5:1 (§5.4).
                style: Type.tileNumber.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: id.onField,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: Space.sm),
              _TileTally(fraction: data?.fraction ?? 0, identity: id),
            ],
          );
        },
      ),
    ];
  }
}

/// Progress as a row of discrete blocks rather than a sliding meter.
///
/// A bar reports; a tally is *earned* — each block is a batch of levels you
/// actually finished, drawn in the same square language as a board cell. Flat
/// fills only, so §4.1.2 holds: there is no gradient anywhere on this screen.
class _TileTally extends StatelessWidget {
  final double fraction;
  final GameIdentity identity;

  /// Twenty reads as a count at 343 dp and still as a bar at 160 dp.
  static const int segments = 20;

  const _TileTally({required this.fraction, required this.identity});

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.0, 1.0);
    // A single finished level must light a block. Rounding to nearest would
    // leave the first eleven levels of a 240-level game looking untouched.
    final lit = f <= 0 ? 0 : math.max(1, (f * segments).round());

    return Row(
      children: [
        for (var i = 0; i < segments; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == segments - 1 ? 0 : 2),
              child: Container(
                height: 4,
                color: i < lit ? identity.onField : identity.onFieldMuted,
              ),
            ),
          ),
      ],
    );
  }
}

/// The per-game mark (§4.1.5).
///
/// These are the same nine drawings that make up the launcher icon — a 3x3 of
/// digits, a clue capsule, discs on felt — rendered once from that single set
/// of vectors and shipped as `assets/marks/<id>.png`, so the game-selection
/// menu matches the app icon exactly. Each is a bespoke drawing of the game's
/// own furniture, still no stock glyph, illustration or emoji; the pixels just
/// come from the icon pipeline instead of a second, drifting hand-port. Drawn
/// over the tile's own field colour, so the transparent PNG carries only ink.
class _GameMark extends StatelessWidget {
  final String gameId;
  final double size;

  const _GameMark({
    required this.gameId,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/marks/$gameId.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          // Only the nine installed games reach the home grid and each ships a
          // mark; a missing asset draws nothing rather than a red error box.
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      );
}

/// Wraps a free-play module's own entry screen in shell chrome so the module
/// does not have to build an AppBar or know about navigation. The bar carries
/// the game's field colour for the same reason level select does: the world
/// changes colour, and that alone says which game you are in.
class _FreePlayHost extends StatelessWidget {
  final FreePlayModule module;

  const _FreePlayHost({required this.module});

  @override
  Widget build(BuildContext context) {
    final id = GameIdentities.byId(module.id);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: id.field,
        foregroundColor: id.onField,
        // A light field (Gold, Cyan) needs dark status-bar glyphs; the other
        // five need light ones.
        systemOverlayStyle: id.isLightField
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        title: Text(
          module.displayName,
          style: Type.tileTitle.copyWith(color: id.onField),
        ),
      ),
      body: module.buildEntry(context),
    );
  }
}
