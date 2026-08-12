import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'widgets/how_to_play.dart';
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
///
/// Two things about that grid were still wrong and are fixed here.
///
/// **The gap between locked and available was a hairline.** Both states shared
/// the resting tint and the only thing separating the one cell you can play
/// from the twenty-seven you cannot was a two-pixel ring. §4.1.6 wants the
/// states told apart BY FILL, so the available cell now takes the field at full
/// strength — the loud end of the same one-colour scale — and keeps the ring on
/// top, in [GameIdentity.onField], which is the only ink guaranteed to clear
/// 4.5:1 on any of the seven fields. A fresh tier is therefore one saturated
/// square among fifty-nine whispers, which is the shape `nonogram-com/03.png`
/// uses for the same job.
///
/// **The numeral was set at chrome scale in a neutral grey.** 22 px on an 84 dp
/// cell is 26% of the cell height and `textSecondary` is a cool grey sitting on
/// a warm tint. The numeral IS the content of this screen, so it is now sized
/// off the cell ([_TierPane._numeralSizeFor]) to land in §4.34's 50-60% band and
/// inked in the game's own ink token. Nothing in the grid is neutral.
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
    // The bar spans the window, so the window is the constraint. Solved here
    // rather than inside a LayoutBuilder because `AppBar.bottom` wants a
    // PreferredSizeWidget and wrapping one just to learn a width this is
    // already known would cost a hardcoded bar height.
    final labelSize =
        _tabLabelSizeFor(MediaQuery.sizeOf(context).width, module.tiers);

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
        actions: [
          // Where a newcomer actually is when the question arises: looking at
          // a game they have never played, deciding whether to open level 1.
          IconButton(
            key: const ValueKey('level-select-rules'),
            tooltip: 'How to play',
            icon: const Icon(Icons.help_outline),
            onPressed: () => showHowToPlay(context, module),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          // Never scrollable. Four tiers in a scrollable bar at 375 dp laid the
          // tabs out at their natural width and let the last one run off the
          // right edge, so the width is shared equally instead.
          isScrollable: false,
          // A gutter at both ends of the bar, so no label can crowd the screen
          // edge. Equal shares centre each label in its own slice, which leaves
          // a short first label (Easy) sitting well inside the screen while a
          // long last one (Expert, with its lock) ends up near the edge —
          // measured at 32 dp of air on the left against 18 on the right, and
          // the wider family this round bundles would have taken that 18 down
          // to 14. The gutter is what keeps the two ends comparable.
          padding: const EdgeInsets.symmetric(horizontal: _tabGutter),
          // Material's default is 16 either side, which alone is a third of the
          // width available to a four-tier bar on a phone.
          labelPadding:
              const EdgeInsets.symmetric(horizontal: _tabLabelPadding),
          // Selection is carried by weight and by the indicator, never by a
          // washed-out label: every tab label sits at full contrast on the
          // field (§5.4).
          labelColor: id.onField,
          unselectedLabelColor: id.onField,
          labelStyle: Type.tileNumber.copyWith(
            fontSize: labelSize,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: Type.tileNumber.copyWith(
            fontSize: labelSize,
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
                // The belt to [_tabLabelSizeFor]'s braces. The solved size
                // should mean nothing ever needs to scale, but a label that
                // somehow still does not fit shrinks rather than clipping.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_unlocked[tier.id] == false) ...[
                        Icon(
                          Icons.lock_outline,
                          size: _tabLockSize,
                          color: id.onField,
                        ),
                        const SizedBox(width: Space.xs),
                      ],
                      Text(tier.label, maxLines: 1, softWrap: false),
                    ],
                  ),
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

  /// Horizontal padding inside one tier tab. Material's default of 16 either
  /// side costs 32 dp of a tab that only has 94 to begin with on a phone.
  static const double _tabLabelPadding = Space.xs;

  /// Inset at both ends of the whole bar, so the outermost label keeps real air
  /// between it and the screen edge.
  static const double _tabGutter = Space.sm;

  /// The padlock on a locked tier's tab. Fixed dp, so it does not scale with
  /// the label and [_tabLabelSizeFor] has to account for it separately.
  static const double _tabLockSize = 13;

  /// Resting size of a tier tab label, and the floor a crowded bar may fall to.
  /// The floor is generous — nothing in the shipped games comes near it — and
  /// exists only so a future tier name cannot drive the type to nothing.
  static const double _tabLabelMaxSize = 15;
  static const double _tabLabelMinSize = 11;

  /// The one font size every tab in this bar uses.
  ///
  /// Solved rather than fixed, for exactly the reason
  /// [_TierPane._numeralSizeFor] is: a bar has to set ONE size for all of its
  /// tabs, and that size is whatever the longest label can live with. Sizing
  /// per tab, or leaving a lone `FittedBox` to rescue the one label that does
  /// not fit, produces a bar whose labels are visibly different sizes — which
  /// is worse than a bar that is uniformly a point smaller.
  ///
  /// This became load-bearing when the app stopped using the platform
  /// neo-grotesque: the bundled family is a wide geometric one, and measured at
  /// 375 dp Minesweeper's "Intermediate" needs 121 dp against the 117 its third
  /// of the bar allows. It was already within a couple of pixels under the old
  /// face, so the fixed size was luck rather than fit. Solved, Sudoku's bar
  /// keeps the full 15 and only Minesweeper's steps down.
  static double _tabLabelSizeFor(double width, List<Tier> tiers) {
    final inner =
        (width - _tabGutter * 2) / tiers.length - _tabLabelPadding * 2;
    var size = _tabLabelMaxSize;
    for (var i = 0; i < tiers.length; i++) {
      // Every tier but the first can carry a lock. Measuring the worst case
      // rather than the current one keeps the type from resizing under the
      // player at the moment a tier unlocks.
      final lock = i == 0 ? 0.0 : _tabLockSize + Space.xs;
      final text = _measureTabLabel(tiers[i].label);
      if (text <= 0) continue;
      final fits = _tabLabelMaxSize * (inner - lock) / text;
      if (fits < size) size = fits;
    }
    return size.clamp(_tabLabelMinSize, _tabLabelMaxSize);
  }

  /// Width of a tab label at [_tabLabelMaxSize], measured at the SELECTED
  /// weight — the wider of the two the bar sets — so selecting a tab can never
  /// make its own label stop fitting.
  static double _measureTabLabel(String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Type.tileNumber.copyWith(
          fontSize: _tabLabelMaxSize,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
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

    // The numeral is sized off the cell, so the cell size has to be known
    // before the grid is built rather than inferred inside it. Same column
    // arithmetic SliverGridDelegateWithMaxCrossAxisExtent does, lifted out so
    // both the delegate and the type read from one answer.
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - Space.md * 2;
        final columns = math.max(
          1,
          (available / (_maxCellExtent + _cellSpacing)).ceil(),
        );
        final cellWidth =
            (available - _cellSpacing * (columns - 1)) / columns;
        final cellHeight = cellWidth / _cellAspect;
        final numeralSize =
            _numeralSizeFor(cellWidth, cellHeight, levels.length);

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(
            Space.md,
            Space.md,
            Space.md,
            Space.md + MediaQuery.of(context).padding.bottom,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: _cellSpacing,
            crossAxisSpacing: _cellSpacing,
            childAspectRatio: _cellAspect,
          ),
          itemCount: levels.length,
          itemBuilder: (context, i) => _LevelCell(
            level: levels[i],
            identity: identity,
            palette: palette,
            numeralSize: numeralSize,
            onTap: levels[i].isPlayable ? () => onPlay(i) : null,
          ),
        );
      },
    );
  }

  /// Widest a cell is allowed to get before another column is added. Five
  /// across at 375 dp.
  ///
  /// It was 84, which gave four across and tiles the player asked to have
  /// shrunk — a level number is a label, not the thing you came to look at,
  /// and at that size a sixty-level tier needed a lot of scrolling to scan.
  /// Still comfortably over the 48dp touch target at five columns.
  static const double _maxCellExtent = 62;

  static const double _cellSpacing = Space.sm;

  /// Width over height. Cells are slightly landscape ON PURPOSE: the numeral
  /// has to clear §4.34's 50-60%-of-the-cell band and a two-digit number is
  /// limited by the cell's WIDTH, not its height, so a portrait cell can only
  /// hit the band by growing a margin the numeral is not allowed to use.
  static const double _cellAspect = 1.1;

  /// Ink height of the numeral as a fraction of the cell height. §4.34 measured
  /// 59% in Good Sudoku and 63% in Knotwords for a board glyph; the level grid
  /// is the same kind of surface — one figure per box, nothing else competing —
  /// so it sits at the bottom of that band rather than below it.
  static const double _numeralOfCell = 0.56;

  /// Breathing room either side of the widest numeral in the tier, on top of
  /// whatever the figure carries inside its own advance.
  ///
  /// Cut from 7 when the app stopped using the platform face. A tabular figure
  /// in the bundled family is designed with 0.028 em of sidebearing built into
  /// its advance — about 1.5 dp at the size this grid sets — where the old
  /// proportional face fitted its advance close to the ink and left this
  /// constant to supply all of the air. Keeping 7 on top of a 0.70 em advance
  /// drove the numeral down to 46% of the cell, under §4.34's 50-60% band;
  /// at 3 it lands at 51%, and the ink still clears the available cell's
  /// 3 dp ring.
  static const double _numeralSideInset = 3;

  /// The one font size every cell in this tier uses.
  ///
  /// Solved against BOTH constraints and clamped to the smaller: the height
  /// target above, and the width the widest level number in the tier needs.
  /// Sizing per cell instead would set "9" bigger than "10" and turn a grid of
  /// sixty figures into a ransom note.
  static double _numeralSizeFor(double width, double height, int levelCount) {
    final digits = '${math.max(1, levelCount)}'.length;
    final byWidth =
        (width - _numeralSideInset * 2) / (digits * Type.digitAdvanceEm);
    final byHeight = height * _numeralOfCell / Type.capHeightEm;
    return math.min(byWidth, byHeight);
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
  /// Under a locked cell. A whisper of the game's colour.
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

  /// An available or a finished cell: the field at full strength, the loud end
  /// of the scale. Both states are things a player acts on, and spending the
  /// whole scale on the difference between "locked" and "not locked" is what
  /// makes the next level findable in a grid of sixty.
  final Color field;
  final Color fieldPressed;

  /// The numeral on a cell you have already been to but not finished.
  final Color ink;

  /// The numeral on a locked cell: the same ink stepped back toward the page.
  ///
  /// Not a neutral grey. `textSecondary` is a cool #5F6368 and the fill under
  /// it is a warm cream, so the biggest thing on the screen was off-hue against
  /// its own cell in every one of the seven games. Stepping the game's own ink
  /// back keeps the whole grid one colour and still leaves locked plainly
  /// quieter than skipped.
  final Color inkQuiet;

  const _CellPalette({
    required this.tint,
    required this.tintPlayed,
    required this.tintPressed,
    required this.field,
    required this.fieldPressed,
    required this.ink,
    required this.inkQuiet,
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

  /// How far [inkQuiet] travels from the game's ink toward the page. Small on
  /// purpose: enough to rank locked below skipped, nowhere near enough to turn
  /// the hue neutral. It still clears 3:1 on the resting tint, which is the
  /// large-text floor and the numeral is very large text.
  static const double _quietInkMix = 0.18;

  factory _CellPalette.resolve(
    PuzzleTokens t,
    GameIdentity id,
    Brightness brightness,
  ) {
    final ink = id.ink(brightness);
    return _CellPalette(
      tint: _toward(t.surface, id.field, _restContrast),
      tintPlayed: _toward(t.surface, id.field, _playedContrast),
      tintPressed: _toward(t.surface, id.field, _pressContrast),
      field: id.field,
      fieldPressed: Color.lerp(
        id.field,
        id.onField,
        _LevelSelectScreenState._pressMix,
      )!,
      ink: ink,
      inkQuiet: Color.lerp(ink, t.surface, _quietInkMix)!,
    );
  }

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
/// tint, skipped is a stronger one, and BOTH cells you can act on take the
/// field at full strength: available with a ring, completed with its stars.
/// Nothing in the grid is neutral and nothing is drawn in `textDisabled`, whose
/// 3.68:1 sat squarely in the band §5.4 rejects.
///
/// Available used to share the resting tint with locked and carry a two-pixel
/// ring as its only distinction, which is what a fresh tier — one playable cell
/// among fifty-nine locked ones — turns into a wall of identical squares. The
/// jump from a 1.14:1 whisper straight to the field is the widest step the
/// one-colour scale has, and it is spent on exactly the cell a player is
/// looking for.
///
/// Skipped keeps its redo mark because "you chose to pass this one" is not a
/// progress state the fill vocabulary can express, and losing it would make a
/// skipped level indistinguishable from an untouched one.
class _LevelCell extends StatefulWidget {
  final LevelProgress level;
  final GameIdentity identity;
  final _CellPalette palette;

  /// Solved once for the whole tier by [_TierPane._numeralSizeFor].
  final double numeralSize;

  final VoidCallback? onTap;

  const _LevelCell({
    required this.level,
    required this.identity,
    required this.palette,
    required this.numeralSize,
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
  /// Pushed far past `Type.tileNumber`'s 16/w600, because across a sixty-cell
  /// grid the number IS the content and the grid is most of the screen. Three
  /// things beyond the size matter:
  ///
  /// * `height: 1.0` with even leading distribution, so the line box is exactly
  ///   the font size and the digit's ink lands optically centred in it. Left on
  ///   the font's own metrics the figure rides about 5% of the cell high, which
  ///   is visible once the glyph is this big.
  /// * A touch of negative tracking, which a heavy grotesque wants at display
  ///   size and which buys back a little of the width "60" needs.
  /// * Tabular (§4.1.10), inherited from `Type.tileNumber`, so digits do not
  ///   jitter between states.
  TextStyle _numeralStyle(Color color, FontWeight weight) =>
      Type.tileNumber.copyWith(
        fontSize: widget.numeralSize,
        fontWeight: weight,
        height: 1,
        leadingDistribution: TextLeadingDistribution.even,
        letterSpacing: -widget.numeralSize * _trackingOfSize,
        color: color,
      );

  /// Negative tracking as a fraction of the font size.
  static const double _trackingOfSize = 0.03;

  @override
  Widget build(BuildContext context) {
    final id = widget.identity;
    final p = widget.palette;
    final level = widget.level;
    final done = level.status == LevelStatus.completed;

    // Quiet to loud, all of it in the game's own colour. The available cell is
    // the only ring on the whole grid, which is what tells it apart from the
    // finished ones now that both carry the field; among the locked ones it is
    // the fill that does the work. There is therefore one border weight or no
    // border at all — §4.33's three-weight ladder is a BOARD rule about
    // teaching a ruleset from line weights, and there is no ruleset here.
    //
    // The ring is drawn in `onField` rather than the game's ink because ink on
    // field is only a guaranteed contrast on some of the seven: Nonogram's
    // light ink sits at 1.31:1 on its own violet field and would have vanished.
    // `onField` clears 4.5:1 on all seven by construction.
    final (Color fill, Color? border, Color text, FontWeight w) =
        switch (level.status) {
      LevelStatus.locked => (p.tint, null, p.inkQuiet, FontWeight.w700),
      LevelStatus.unlocked => (
          p.field,
          id.onField,
          id.onField,
          FontWeight.w800,
        ),
      LevelStatus.completed => (p.field, null, id.onField, FontWeight.w800),
      LevelStatus.skipped => (p.tintPlayed, null, p.ink, FontWeight.w700),
    };

    // Press is a fill change and nothing else: no scale, no elevation, no
    // Material ripple (§4.29, §5.1). A cell already carrying the field darkens
    // toward its own ink; a tinted cell deepens its own tint, so the press
    // stays inside the game's colour rather than falling back to a neutral grey
    // wash. Keyed off the fill rather than off "is it finished", because the
    // available cell now carries the field too — and it is the ONLY cell in the
    // grid that is ever pressed.
    final pressed = fill == p.field ? p.fieldPressed : p.tintPressed;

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
              : Border.all(color: border, width: Strokes.boundary),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // One line, always. The size is solved against
            // `Type.digitAdvanceEm` — the BUNDLED family's advance — so with
            // that family loaded the widest numeral in the tier fits the cell
            // by construction. Under any other face it does not: the engine's
            // fallback, a face without these glyphs, or the test binding's
            // 1.0-em stand-in all make the figure wider than solved for, and a
            // wrapping numeral doubles the line box and bursts the cell. The
            // numeral is a number, so wrapping it is never the right answer
            // anyway — clipping a digit is a cosmetic loss, blowing the grid's
            // row height is a layout failure.
            Text(
              '${level.levelIndex + 1}',
              maxLines: 1,
              softWrap: false,
              style: _numeralStyle(text, w),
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
              Icon(Icons.redo, size: 12, color: p.ink),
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
