import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show
        MatrixUtils,
        RenderBox,
        RenderCustomPaint,
        RenderDecoratedBox,
        RenderImage,
        RenderObject,
        RenderParagraph,
        RenderRepaintBoundary;
import 'package:flutter/services.dart' show HapticFeedback;

import '../../theme/tokens.dart';
import 'indicators.dart';

/// The completion celebration (VISUAL_BAR §4.2).
///
/// Everything here is hand-rolled against one [AnimationController] running the
/// §3.3 timeline: no confetti package, no Lottie, no Rive, no network. The
/// controller is the single clock, so the whole surface fast-forwards to its
/// settled state on a tap and lands fully settled under reduce motion without
/// any beat being special-cased.

/// The face a control's label must be set in, given the surface it sits on.
///
/// Every other word on this screen inherits its family: a `Text` whose style
/// carries `fontFamily: null` merges with the ambient [DefaultTextStyle], which
/// `Material` seeds from `theme.textTheme.bodyMedium`. A button does not.
/// `ButtonStyleButton` hands its resolved `textStyle` straight to its own inner
/// `Material`, and `Material` **replaces** the ambient default rather than
/// merging with it — so a button style built from a `Type` constant is the one
/// place in the app that inherits nothing, and while `Type.family` is still
/// null (§14) its label drops to whatever face the engine falls back to. On a
/// capture that is a row of solid bars where the words should be.
///
/// Borrowing the family (and its fallbacks) from the ambient style is what
/// keeps a button label in the same font as the headline above it, and it keeps
/// working unchanged the day `Type.family` is filled in — at which point the
/// explicit family wins and this is a no-op.
///
/// The theme's own `bodyMedium` is the second source on purpose: it is exactly
/// what `Material` seeds the ambient default from, and it is still reachable
/// from a context that sits *above* this surface's `Material`, where
/// [DefaultTextStyle.of] would return the empty fallback.
TextStyle _labelStyle(BuildContext context, TextStyle style) {
  if (style.fontFamily != null) return style;
  final ambient = DefaultTextStyle.of(context).style;
  final body = Theme.of(context).textTheme.bodyMedium;
  return style.copyWith(
    fontFamily: ambient.fontFamily ?? body?.fontFamily,
    fontFamilyFallback:
        ambient.fontFamilyFallback ?? body?.fontFamilyFallback,
  );
}

// ---------------------------------------------------------------- the trophy

/// The player's own finished board, lifted off the play surface as a bitmap so
/// it can be handed back as the trophy (§4.13, §4.14).
///
/// Capturing the live board rather than re-rendering it is what makes one
/// implementation serve all seven games: whatever distinction a module already
/// draws between a given and the player's own entry survives into the
/// celebration, Jigsaw hands back the assembled picture and Word Search the
/// grid with every word struck through, and no module grows a "draw me a
/// trophy" hook it would then have to keep in sync.
@immutable
class BoardTrophy {
  final ui.Image image;

  /// The part of [image] that is actually the finished puzzle, in image
  /// pixels. The capture covers the whole play surface, so this crop is what
  /// keeps a stray pad key or an empty tray out of the frame.
  final Rect source;

  const BoardTrophy({required this.image, required this.source});

  double get aspectRatio => source.width / source.height;

  void dispose() => image.dispose();

  /// Below this, in logical pixels on either axis, a crop is not worth
  /// showing and the whole capture is used instead.
  static const double _minExtent = 24;

  /// Two blocks of content this far apart vertically, in logical pixels, are
  /// different things. Sized so that the leading between two lines of a
  /// cryptogram never splits them, while the ~170 px of dead space between a
  /// finished Sudoku grid and the one pad key still standing always does.
  static double _gapLimit(double height) => math.max(24, height * 0.08);

  /// A container is allowed to become the crop when it wraps the content this
  /// tightly. It is what pulls the frame back out to a grid's own border after
  /// the content scan has stopped at the outermost digits.
  static const double _snapSlack = 1.6;

  /// The most frames [capture] will wait for the board to stop moving.
  ///
  /// The board is mid-transition at the instant the puzzle completes: the cell
  /// the last mark landed in is easing between fills over [Motion.traverse]
  /// and its glyph is squash-settling over [Motion.settle]. A bitmap lifted
  /// from the first frame after that catches both halfway, and half a
  /// transition is exactly what the card would then hand back — a fill that
  /// has not arrived under ink that has already changed to match it.
  ///
  /// 24 frames is 400 ms at 60 Hz, comfortably past the longest board
  /// transition in the app. It is a ceiling and not a wait: a board that has
  /// already settled costs one frame, which is what this always cost. Bounded
  /// so that a board which never stops moving cannot hold the celebration back
  /// — the trophy is worth one frame of patience and not one frame more.
  static const int _settleFrames = 24;

  /// Best effort, always. A celebration that cannot show the board is worth
  /// enormously more than a celebration that fails to appear, so every failure
  /// path here returns null and the surface simply drops the card.
  ///
  /// Deliberately synchronous once the frame has landed. `toImage` and
  /// `toByteData` both need REAL async — `matchesGoldenFile` wraps its own
  /// capture in `runAsync` for exactly that reason — and awaiting either one
  /// inside a widget test parks the completion flow forever, so the
  /// celebration would never appear under test at all. `toImageSync` plus a
  /// crop measured off the render tree needs neither.
  static Future<BoardTrophy?> capture({
    required GlobalKey boundaryKey,
    required double pixelRatio,
  }) async {
    try {
      // The boundary has to have finished painting before it can be
      // rasterised, and the completion tick lands mid-frame. It also has to
      // have finished MOVING — see [_settleFrames]. `transientCallbackCount`
      // is the count of live ticker callbacks, so it reaching zero is the
      // whole tree saying it has nothing left to animate, which is a stronger
      // and cheaper statement than any board could make about itself.
      final binding = WidgetsBinding.instance;
      for (var i = 0; i < _settleFrames; i++) {
        await binding.endOfFrame;
        if (binding.transientCallbackCount == 0) break;
      }
      final object = boundaryKey.currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary || !object.hasSize) return null;

      final ratio = pixelRatio.clamp(1.0, 2.0);
      final crop = _contentRect(object);
      final image = object.toImageSync(pixelRatio: ratio);
      final whole = Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );
      return BoardTrophy(
        image: image,
        source: crop == null
            ? whole
            : Rect.fromLTRB(
                crop.left * ratio,
                crop.top * ratio,
                crop.right * ratio,
                crop.bottom * ratio,
              ).intersect(whole),
      );
    } catch (_) {
      // toImageSync throws if the layer was never painted, and a platform may
      // refuse the read outright. Neither is worth failing a level over.
      return null;
    }
  }

  /// Whether this render object put a mark on the board, as opposed to merely
  /// occupying space on it.
  ///
  /// The distinction is the whole of the crop. "A box with no children" is an
  /// appealing proxy for "something is drawn here" and it is a wrong one, in
  /// two ways that both fire on a finished Sudoku:
  ///
  /// * A digit with all nine placed **leaves the pad**, and its slot stays
  ///   behind as a `SizedBox.shrink`. A `SizedBox` inside a `GridView` is
  ///   handed the tile's own TIGHT constraints, and tight constraints beat the
  ///   box's own — so `shrink` is not 0x0 there, it is a full-size, entirely
  ///   invisible leaf. Nine of them tiled the slab and bridged the very gap
  ///   between the grid and the erase key that the block scan below exists to
  ///   find, which is how the trophy card came back as a grid, 300 logical
  ///   pixels of empty gold, and one lonely eraser.
  /// * The pad sits in a scrollable, and a scrollable on Android wraps its
  ///   viewport in a `GlowingOverscrollIndicator` — a `CustomPaint` spanning
  ///   the whole viewport that draws nothing at all until you drag past the
  ///   end. A second bridge across the same gap.
  ///
  /// Paragraphs, images, decorations and painters do draw. A `CustomPaint`
  /// with a **child** is a decorator wrapped around other content — its own
  /// painter is as likely to be that overscroll glow as anything — so only a
  /// childless one counts. Every board painter in this app is childless
  /// (Kakuro's clue wedges, Jigsaw's mat and tray pieces); the one that is not
  /// is Sudoku's grid-line overlay, whose exact rectangle is already carried
  /// by the eighty-one cell decorations underneath it.
  static bool _marks(RenderBox node) =>
      node is RenderParagraph ||
      node is RenderImage ||
      node is RenderDecoratedBox ||
      (node is RenderCustomPaint && node.child == null);

  /// The part of the play surface that is actually the finished puzzle, in
  /// logical pixels relative to [root].
  ///
  /// A plain bounding box is not enough. When Sudoku is finished every digit
  /// has left the pad, so the box would stretch from the top of the grid down
  /// to the one key still standing — the eraser — and hand back a grid with a
  /// lonely button floating beneath it. Grouping content into vertical blocks
  /// and keeping the heaviest picks the puzzle and drops the leftovers, which
  /// only works if "content" means [_marks] and nothing else.
  static Rect? _contentRect(RenderRepaintBoundary root) {
    final bounds = Offset.zero & root.size;
    final content = <Rect>[]; // things that draw
    final frames = <Rect>[]; // every box, for the snap-out below

    void walk(RenderObject node) {
      if (node is RenderBox && node.hasSize && !node.debugNeedsLayout) {
        final rect = MatrixUtils.transformRect(
          node.getTransformTo(root),
          Offset.zero & node.size,
        );
        // A scrollable's off-screen children are still in the tree and would
        // drag the crop out past the frame.
        if (rect.overlaps(bounds) && rect.width > 1 && rect.height > 1) {
          final visible = rect.intersect(bounds);
          frames.add(visible);
          // Every box is a candidate frame for the snap-out below; only the
          // ones that actually draw are content.
          if (_marks(node)) content.add(visible);
        }
      }
      node.visitChildren(walk);
    }

    walk(root);
    if (content.isEmpty) return null;
    content.sort((a, b) => a.top.compareTo(b.top));

    final gap = _gapLimit(root.size.height);
    Rect? best;
    var bestWeight = 0.0;
    Rect? block;
    var weight = 0.0;
    for (final rect in content) {
      if (block != null && rect.top > block.bottom + gap) {
        if (weight > bestWeight) {
          bestWeight = weight;
          best = block;
        }
        block = null;
        weight = 0;
      }
      block = block == null ? rect : block.expandToInclude(rect);
      weight += rect.width * rect.height;
    }
    if (block != null && weight > bestWeight) best = block;
    if (best == null) return null;

    // Snap out to the tightest container that already wraps the block, so a
    // grid keeps its own border and a row of blank cells along one edge is not
    // sliced off.
    final block0 = best;
    final area = block0.width * block0.height;
    var winner = block0;
    var winnerArea = double.infinity;
    for (final f in frames) {
      if (f.left > block0.left + 1 ||
          f.top > block0.top + 1 ||
          f.right < block0.right - 1 ||
          f.bottom < block0.bottom - 1) {
        continue;
      }
      final fArea = f.width * f.height;
      if (fArea < area || fArea > area * _snapSlack || fArea >= winnerArea) {
        continue;
      }
      winnerArea = fArea;
      winner = f;
    }

    if (winner.width < _minExtent || winner.height < _minExtent) return null;
    return winner;
  }
}

// --------------------------------------------------------------- the surface

/// Full-bleed completion surface: the field floods, a sunburst turns behind it,
/// one burst of confetti falls, and the player's finished board arrives on a
/// card. Stats stay because they are useful; they stop being the headline.
class CelebrationSurface extends StatefulWidget {
  /// Whose colour the world turns. Governs field, sunburst ray, confetti set
  /// and the ink on the primary button.
  final GameIdentity identity;

  /// The finished board, or null when the capture could not be made — in which
  /// case the card is dropped rather than faked.
  final BoardTrophy? trophy;

  /// One or two words (§4.20). The emotion; the stats carry the substance.
  final String headline;

  /// One short line of earned, local, factual praise. Empty hides it.
  final String accolade;

  /// Ladder runs only. Null hides the star row entirely rather than showing
  /// three empty sockets on a free-play puzzle that has no star thresholds.
  final int? stars;

  final Duration elapsed;
  final Duration? par;
  final int mistakes;

  /// Null when hints are switched off, which is the default — a permanent
  /// "Hints 0" column is noise, and §4.21 is happy with two stat lines.
  final int? hintsUsed;

  /// Last level of a tier. Buys the bigger burst and the second emitter; there
  /// is no second wave at any tier (§4.25).
  final bool milestone;

  /// Gated by the player's setting, exactly like everywhere else (§3.4).
  final bool haptics;

  final String primaryLabel;
  final VoidCallback onPrimary;

  /// Null hides the control. Free play has no next level and nothing sensible
  /// to replay, so it gets the primary button alone.
  final VoidCallback? onReplay;
  final VoidCallback? onBack;

  const CelebrationSurface({
    super.key,
    required this.identity,
    required this.trophy,
    required this.headline,
    required this.accolade,
    required this.stars,
    required this.elapsed,
    required this.par,
    required this.mistakes,
    required this.hintsUsed,
    required this.milestone,
    required this.haptics,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onReplay,
    required this.onBack,
  });

  @override
  State<CelebrationSurface> createState() => _CelebrationSurfaceState();
}

class _CelebrationSurfaceState extends State<CelebrationSurface>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  List<_Flake> _flakes = const [];
  bool _reduced = false;
  int _hapticsDone = 0;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: Motion.celebrationTotal,
    )..addListener(_pulse);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_flakes.isNotEmpty || _clock.isAnimating || _clock.value == 1) return;

    _reduced = Motion.reduced(context);
    if (_reduced) {
      // §3.5: no controller may be left running, nothing may pop, no particle
      // is emitted and no haptic fires — but every beat still reads as done,
      // so this frame is identical to a settled full-motion frame.
      _clock.value = 1;
      _hapticsDone = 3;
      return;
    }
    _flakes = _seedFlakes();
    _clock.forward();
  }

  @override
  void dispose() {
    _clock
      ..removeListener(_pulse)
      ..dispose();
    super.dispose();
  }

  /// Particles are seeded ONCE, from a fixed seed, and never inside `paint()`
  /// — calling Random() per frame re-randomises the field and draws static
  /// instead of confetti (§4.16, §5.2).
  List<_Flake> _seedFlakes() {
    final rng = math.Random(ConfettiSpec.seed);
    final palette = widget.identity.confetti;
    final count = widget.milestone
        ? ConfettiSpec.milestoneCount
        : ConfettiSpec.count;

    // A milestone fires two emitters, half the spread either side of vertical.
    // The horizontal component of a launch is its rise times the tangent of
    // that lean, which is the only reason the two cannons read as two.
    final lean = widget.milestone
        ? math.tan(ConfettiSpec.milestoneEmitterSpreadDegrees / 2 * math.pi / 180)
        : 0.0;

    return List<_Flake>.generate(count, (i) {
      final side = i.isEven ? 1.0 : -1.0;
      final rise = ConfettiSpec.launchImpulse * (0.6 + rng.nextDouble() * 0.8);
      return _Flake(
        x0: 0.02 + rng.nextDouble() * 0.96 + side * lean * 0.5,
        y0: 0.34 + rng.nextDouble() * 0.18,
        vx: (rng.nextDouble() * 2 - 1) * ConfettiSpec.drift + side * lean * rise,
        rise: rise,
        spin0: rng.nextDouble() * math.pi * 2,
        spinRate: (rng.nextDouble() * 2 - 1) * ConfettiSpec.spinTurns * math.pi * 2,
        flipRate: (0.5 + rng.nextDouble()) * ConfettiSpec.spinTurns * math.pi * 2,
        life: 0.8 + rng.nextDouble() * 0.2,
        color: palette[rng.nextInt(palette.length)],
      );
    });
  }

  /// Light, light, medium reads as a cadence with a resolution; three
  /// identical mediums inside half a second is a buzz (§3.4).
  void _pulse() {
    if (!widget.haptics || _reduced || _hapticsDone >= 3) return;
    final earned = widget.stars;
    final now = _clock.value * Motion.celebrationTotal.inMicroseconds;
    while (_hapticsDone < 3) {
      final at = Motion.beatStar1 + Motion.starStagger * _hapticsDone;
      if (now < at.inMicroseconds) break;
      if (earned == null) {
        // Free play has no star row to punctuate, so the moment the card has
        // landed gets one beat and that is the whole cadence.
        HapticFeedback.mediumImpact();
        _hapticsDone = 3;
        return;
      }
      if (_hapticsDone < earned) {
        _hapticsDone == 2
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.lightImpact();
      }
      _hapticsDone++;
    }
  }

  /// §3.3: a tap anywhere fast-forwards to the settled state rather than
  /// cancelling, so a player who skips lands on the finished frame and never
  /// on a half-drawn one.
  void _settleNow() {
    if (!_clock.isAnimating) return;
    _hapticsDone = 3; // never dump three haptics into one frame
    _clock
      ..stop()
      ..value = 1;
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final id = widget.identity;

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _settleNow,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Field flood + the one wedge fan the app is allowed (§2.4).
            RepaintBoundary(
              child: CustomPaint(
                painter: _FieldPainter(
                  animation: _clock,
                  field: id.field,
                  ray: id.sunburstRay,
                ),
              ),
            ),
            SafeArea(child: _content(t, id)),
            // §3.5.2: under reduce motion the confetti layer is not inserted
            // at all, rather than inserted with nothing to draw.
            if (!_reduced)
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _ConfettiPainter(
                      animation: _clock,
                      flakes: _flakes,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(PuzzleTokens t, GameIdentity id) {
    return LayoutBuilder(
      builder: (context, box) {
        // Landscape on a handset leaves about 330 logical pixels of height.
        // The headline and the praise line are the two things that can go.
        final compact = box.maxHeight < 560;
        final gap = compact ? Space.sm : Space.lg;

        return Center(
          child: ConstrainedBox(
            // Past this the column stops growing and starts floating, which is
            // what the reference win screens do on a tablet.
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                Space.lg,
                compact ? Space.md : Space.xl,
                Space.lg,
                Space.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _headline(id, compact),
                  SizedBox(height: gap),
                  if (widget.stars != null) ...[
                    _CelebrationStars(
                      animation: _clock,
                      stars: widget.stars!,
                      ink: id.onField,
                      muted: id.onFieldMuted,
                      field: id.field,
                      size: compact ? 28 : 40,
                    ),
                    SizedBox(height: gap),
                  ],
                  if (widget.trophy != null)
                    Expanded(
                      child: _TrophyCard(
                        animation: _clock,
                        trophy: widget.trophy!,
                        card: t.celebrationCard,
                        shadow: t.chromeShadow,
                      ),
                    )
                  else
                    const Spacer(),
                  SizedBox(height: gap),
                  _stats(id),
                  SizedBox(height: compact ? Space.md : Space.lg),
                  // This context, not the state's: it sits below the Material
                  // that carries the surface's DefaultTextStyle.
                  _buttons(context, t, id),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _headline(GameIdentity id, bool compact) {
    return _Beat(
      animation: _clock,
      start: Motion.beatHeadline,
      length: Motion.enter,
      offsetY: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            widget.headline,
            textAlign: TextAlign.center,
            style: Type.celebration.copyWith(
              fontSize: compact ? 30.0 : Type.celebration.fontSize,
              color: id.onField,
            ),
          ),
          if (widget.accolade.isNotEmpty && !compact) ...[
            const SizedBox(height: Space.sm),
            Text(
              widget.accolade,
              textAlign: TextAlign.center,
              // Subordinate by weight and size, never by opacity: this sits on
              // a saturated field and has to clear 4.5:1 (§5.4).
              style: TextStyle(
                fontFamily: Type.family,
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: id.onField,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Two or three lines, every one a local fact about this run (§4.21). No
  /// score, no comparison to anybody, no delta chip.
  Widget _stats(GameIdentity id) {
    final hints = widget.hintsUsed;
    return _Beat(
      animation: _clock,
      start: Motion.beatStats,
      length: Motion.panel,
      offsetY: Motion.statsEnterOffsetY,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Stat(
              label: 'TIME',
              value: TimerLabel.format(widget.elapsed),
              caption: widget.par == null
                  ? null
                  : 'par ${TimerLabel.format(widget.par!)}',
              ink: id.onField,
            ),
          ),
          Expanded(
            child: _Stat(
              label: 'MISTAKES',
              value: '${widget.mistakes}',
              caption: null,
              ink: id.onField,
            ),
          ),
          if (hints != null)
            Expanded(
              child: _Stat(
                label: 'HINTS',
                value: '$hints',
                caption: null,
                ink: id.onField,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context, PuzzleTokens t, GameIdentity id) {
    final ink = id.inkOf(context);
    final replay = widget.onReplay;
    final back = widget.onBack;

    return _Beat(
      animation: _clock,
      start: Motion.beatButton,
      length: Motion.buttonDuration,
      offsetY: 8,
      // §4.18: live at 650 ms while the confetti runs to 2400 ms. Actionable
      // before ornamental.
      gateInput: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            autofocus: true,
            onPressed: widget.onPrimary,
            style: FilledButton.styleFrom(
              backgroundColor: t.celebrationCard,
              foregroundColor: ink,
              elevation: 0,
              minimumSize: const Size.fromHeight(52),
              shape: const RoundedRectangleBorder(
                borderRadius: Radii.chromeMediumAll,
              ),
              // Through _labelStyle, or the label loses the app's face
              // entirely — see the note on that function.
              textStyle: _labelStyle(
                context,
                Type.tileTitle.copyWith(fontSize: 17),
              ),
            ).copyWith(
              // A press is a fill change, not a spreading ink blot (§4.29).
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStatePropertyAll(
                id.field.withValues(alpha: 0.12),
              ),
            ),
            child: Text(widget.primaryLabel),
          ),
          if (replay != null || back != null) ...[
            const SizedBox(height: Space.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (replay != null)
                  _SecondaryButton(
                    label: 'Replay',
                    ink: id.onField,
                    overlay: id.onFieldMuted,
                    onPressed: replay,
                  ),
                if (back != null)
                  _SecondaryButton(
                    label: 'Levels',
                    ink: id.onField,
                    overlay: id.onFieldMuted,
                    onPressed: back,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One element arriving on the §3.3 timeline: fade plus a short rise, driven
/// off the shared clock so nothing here owns a controller of its own.
class _Beat extends StatelessWidget {
  final Animation<double> animation;
  final Duration start;
  final Duration length;
  final double offsetY;

  /// True where the element must not be hit-testable before its beat, so
  /// "live at 650 ms" is a fact rather than a comment.
  final bool gateInput;
  final Widget child;

  const _Beat({
    required this.animation,
    required this.start,
    required this.length,
    required this.offsetY,
    required this.child,
    this.gateInput = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final f = Motion.enterC.transform(
          Motion.beat(animation.value, start, length),
        );
        final content = Opacity(
          opacity: f.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, offsetY * (1 - f)),
            child: child,
          ),
        );
        return gateInput
            ? IgnorePointer(ignoring: f <= 0, child: content)
            : content;
      },
      child: child,
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;
  final Color ink;

  const _Stat({
    required this.label,
    required this.value,
    required this.caption,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final sub = caption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(value, style: Type.statValue.copyWith(color: ink)),
        const SizedBox(height: 2),
        Text(label, style: Type.statLabel.copyWith(color: ink)),
        if (sub != null)
          Text(
            sub,
            style: Type.statLabel.copyWith(fontSize: 11, color: ink),
          ),
      ],
    );
  }
}

/// A text control sitting directly on the field. No container, no border, no
/// ripple — the field is the surface.
class _SecondaryButton extends StatelessWidget {
  final String label;
  final Color ink;
  final Color overlay;
  final VoidCallback onPressed;

  const _SecondaryButton({
    required this.label,
    required this.ink,
    required this.overlay,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(88, Space.touchTarget),
        shape: const RoundedRectangleBorder(
          borderRadius: Radii.chromeMediumAll,
        ),
        // Same trap as the primary button: a ButtonStyle textStyle replaces
        // the ambient DefaultTextStyle instead of merging with it.
        textStyle: _labelStyle(
          context,
          const TextStyle(
            fontFamily: Type.family,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ).copyWith(
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStatePropertyAll(overlay),
      ),
      child: Text(label),
    );
  }
}

/// The finished board on a white card with one soft shadow — the single thing
/// in this app allowed to cast (§5.1).
///
/// The card has no size of its own: it is a [Space.md] frame drawn around
/// whatever shape [BoardTrophy.source] turned out to be, so a square grid
/// arrives as a square card and a wide one as a wide card. That only reads as
/// snug if the crop is honest — a crop carrying dead space carries it into the
/// card as well, and the card cannot tell the difference.
class _TrophyCard extends StatelessWidget {
  final Animation<double> animation;
  final BoardTrophy trophy;
  final Color card;
  final Color shadow;

  const _TrophyCard({
    required this.animation,
    required this.trophy,
    required this.card,
    required this.shadow,
  });

  @override
  Widget build(BuildContext context) {
    final board = Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: Radii.chromeLargeAll,
        boxShadow: Elevation.card(shadow),
      ),
      padding: const EdgeInsets.all(Space.md),
      child: AspectRatio(
        aspectRatio: trophy.aspectRatio,
        child: ClipRRect(
          borderRadius: Radii.smallAll,
          child: CustomPaint(
            painter: _TrophyPainter(image: trophy.image, source: trophy.source),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final f = Motion.enterC.transform(
          Motion.beat(animation.value, Motion.beatCard, Motion.panel),
        );
        return Center(
          child: Opacity(
            opacity: f.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, Motion.cardEnterOffsetY * (1 - f)),
              child: Transform.scale(
                scale: Motion.cardEnterScale + (1 - Motion.cardEnterScale) * f,
                child: child,
              ),
            ),
          ),
        );
      },
      child: board,
    );
  }
}

class _TrophyPainter extends CustomPainter {
  final ui.Image image;
  final Rect source;

  const _TrophyPainter({required this.image, required this.source});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      source,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_TrophyPainter old) =>
      old.image != image || old.source != source;
}

// ------------------------------------------------------------------ the stars

/// Three stars landing one at a time, [Motion.starStagger] apart, on
/// [Motion.pop] (§4.23). Drawn rather than iconised: a five-point path is four
/// lines of trigonometry and it means the star is the same shape at any size.
class _CelebrationStars extends StatelessWidget {
  final Animation<double> animation;
  final int stars;
  final Color ink;
  final Color muted;

  /// The field the stars are standing on. Only the lit facet uses it, and only
  /// through [_facetMix] — see [_StarPainter].
  final Color field;
  final double size;

  const _CelebrationStars({
    required this.animation,
    required this.stars,
    required this.ink,
    required this.muted,
    required this.field,
    required this.size,
  });

  /// The third star peaks 8% harder than the first two. [Motion.pop] tops out
  /// around 1.15, so this lands near 1.16 and is clamped to the house ceiling
  /// either way — anything above 1.25 reads as a reward chest.
  static const double _thirdStarExtraPeak = 0.022;

  /// How far the lit facet of an earned star travels from its ink toward the
  /// field it is lying on.
  ///
  /// A flat [GameIdentity.onField] silhouette is legible and reads as
  /// unfinished — the reference win screens draw a struck object with a lit
  /// side and an edge, not a stencil. Mixing the two colours the surface
  /// already owns is what makes one rule serve all seven fields: `onField` is
  /// guaranteed >= 4.5:1 against `field` (§2.2), so a third of the way between
  /// them is always a real step away from the body and still well clear of the
  /// field behind it. On Sudoku's gold that is a warm bronze on near-black; on
  /// Nonogram's violet it is a pale lilac on white. Lit from the left in both.
  ///
  /// Derived from tokens rather than declared as one: it is a shading rule,
  /// not a colour, and a new game identity gets its facet for free.
  static const double _facetMix = 0.34;

  @override
  Widget build(BuildContext context) {
    final facet = Color.lerp(ink, field, _facetMix)!;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.sm),
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final f = Motion.beat(
                  animation.value,
                  Motion.beatStar1 + Motion.starStagger * i,
                  Motion.enter,
                );
                final p = Motion.pop.transform(f);
                // (p - f) is the overshoot excess: zero at both ends of the
                // beat, widest at the peak, so boosting it cannot push the
                // start or the settle off 0 and 1.
                final boost = i == 2 ? _thirdStarExtraPeak : 0.0;
                final scale = (p + (p - f).clamp(0.0, 1.0) * boost)
                    .clamp(0.0, Motion.overshootMax);
                return Transform.scale(scale: scale, child: child);
              },
              child: CustomPaint(
                size: Size.square(size),
                painter: _StarPainter(
                  filled: i < stars,
                  color: i < stars ? ink : muted,
                  facet: facet,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// An earned star is drawn as a struck object, not a stencil: a body in the
/// field's ink, a bevel around it, and the left half lit. Unearned stays the
/// outline it was — an empty socket has nothing to catch the light.
class _StarPainter extends CustomPainter {
  final bool filled;
  final Color color;

  /// The lit tone, mixed from the two colours this surface already owns. See
  /// `_CelebrationStars._facetMix`.
  final Color facet;

  const _StarPainter({
    required this.filled,
    required this.color,
    required this.facet,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(size.width / 2, size.height / 2);
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r : r * 0.44;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(a) * radius, math.sin(a) * radius);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();

    if (!filled) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = Strokes.rule
          ..strokeJoin = StrokeJoin.round,
      );
      return;
    }

    // The bevel goes down FIRST, as a centred stroke: the fill that follows
    // covers its inner half, so exactly half a rule's width of the lit tone is
    // left standing outside the silhouette. That is the edge definition — the
    // shape stops being a hole cut in the field and starts being a thing lying
    // on it — and it costs the star no size, because a centred stroke grows
    // the mark by one pixel rather than the layout by anything.
    canvas.drawPath(
      path,
      Paint()
        ..color = facet
        ..style = PaintingStyle.stroke
        ..strokeWidth = Strokes.rule
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(path, Paint()..color = color);

    // No second tone across the face. A struck-medal facet was tried here — the
    // left half repainted in `facet`, clipped at the vertical axis — and it read
    // as a HALF STAR, because a straight chord down the centre of a five-point
    // star is how half a star is drawn everywhere a rating appears. Three
    // earned stars under "A perfect run." came out looking like one and a half.
    // The rim stroke above is all the definition the shape needs; the face
    // stays one flat tone.
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.filled != filled || old.color != color || old.facet != facet;
}

// ------------------------------------------------------------ field + confetti

/// The flood and the sunburst. One painter, because they share a clock and the
/// fan is drawn straight onto the field it is a shade off.
class _FieldPainter extends CustomPainter {
  final Animation<double> animation;
  final Color field;
  final Color ray;

  _FieldPainter({
    required this.animation,
    required this.field,
    required this.ray,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final flood = Motion.standard.transform(
      Motion.beat(animation.value, Motion.beatFlood, Motion.floodDuration),
    );
    if (flood <= 0) return;

    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = field.withValues(alpha: flood));

    // §2.4: the ray sits 1.10-1.35:1 against its field. That is the whole
    // trick — it has to read as light, not as stripes.
    final centre = Offset(
      size.width * SunburstSpec.centerXFraction,
      size.height * SunburstSpec.centerYFraction,
    );
    final radius =
        math.sqrt(size.width * size.width + size.height * size.height) *
            SunburstSpec.radiusFactor;
    final spin = SunburstSpec.rotationDegrees *
        math.pi /
        180 *
        Motion.beat(animation.value, Motion.beatConfetti, Motion.confetti);
    final step = math.pi * 2 / SunburstSpec.wedges;
    final paint = Paint()..color = ray.withValues(alpha: flood);

    canvas.save();
    canvas.clipRect(rect);
    for (var i = 0; i < SunburstSpec.wedges; i += 2) {
      final a0 = spin + i * step;
      final a1 = a0 + step;
      canvas.drawPath(
        Path()
          ..moveTo(centre.dx, centre.dy)
          ..lineTo(
            centre.dx + math.cos(a0) * radius,
            centre.dy + math.sin(a0) * radius,
          )
          ..lineTo(
            centre.dx + math.cos(a1) * radius,
            centre.dy + math.sin(a1) * radius,
          )
          ..close(),
        paint,
      );
    }
    canvas.restore();
  }

  /// The animation drives repaint through `super(repaint:)`, so no widget
  /// rebuild happens per frame (§4.16).
  @override
  bool shouldRepaint(_FieldPainter old) => false;
}

/// One confetti particle. Everything about it is decided once, at seed time.
class _Flake {
  /// Emit position, as a fraction of the surface.
  final double x0;
  final double y0;

  /// Horizontal travel over the particle's whole life, as a fraction of width.
  final double vx;

  /// Upward impulse, as a fraction of height. Gravity beats it early: the apex
  /// lands at rise / (2 * gravity), about 190 ms into a 2400 ms life.
  final double rise;

  final double spin0;
  final double spinRate;
  final double flipRate;

  /// Slight per-particle life variation, so the burst thins out instead of
  /// switching off.
  final double life;

  final Color color;

  const _Flake({
    required this.x0,
    required this.y0,
    required this.vx,
    required this.rise,
    required this.spin0,
    required this.spinRate,
    required this.flipRate,
    required this.life,
    required this.color,
  });
}

/// One emit, never a re-emitting emitter (§4.17). Continuous emission is what
/// makes repeat viewing exhausting: the motion never resolves and the eye
/// never gets to rest.
class _ConfettiPainter extends CustomPainter {
  final Animation<double> animation;
  final List<_Flake> flakes;

  _ConfettiPainter({required this.animation, required this.flakes})
      : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (flakes.isEmpty) return;
    final t = Motion.fall.transform(
      Motion.beat(animation.value, Motion.beatConfetti, Motion.confetti),
    );
    if (t <= 0 || t >= 1) return;

    final paint = Paint();
    // Not const: Rect.fromCenter divides, so it is not a const constructor.
    final body = Rect.fromCenter(
      center: Offset.zero,
      width: ConfettiSpec.width,
      height: ConfettiSpec.height,
    );

    for (final f in flakes) {
      final lt = t / f.life;
      if (lt >= 1) continue;

      // Gravity is an acceleration, so the drop is quadratic in t. A linear dy
      // makes confetti drift instead of fall, which reads as a screensaver.
      final y = (f.y0 + (-f.rise * lt + ConfettiSpec.gravity * lt * lt)) *
          size.height;
      if (y > size.height + ConfettiSpec.height) continue;
      final x = (f.x0 + f.vx * lt) * size.width;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(f.spin0 + f.spinRate * lt);
      // Squashing one axis on a cosine is the paper tumbling edge-on. It stays
      // a rectangle throughout: never a circle, never a star, never a ribbon.
      canvas.scale(1, math.cos(f.spin0 + f.flipRate * lt).abs().clamp(0.15, 1.0));
      // Alpha fades linearly across the WHOLE life. A late cliff-fade pulls
      // the eye back to the effect exactly when you want it gone (§5.2).
      canvas.drawRect(
        body,
        paint..color = f.color.withValues(alpha: 1 - lt),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
