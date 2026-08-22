import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'cryptogram_module.dart';

class CryptogramBoard extends StatefulWidget {
  final CryptogramModule module;
  final GameSession session;

  const CryptogramBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<CryptogramBoard> createState() => _CryptogramBoardState();
}

class _CryptogramBoardState extends State<CryptogramBoard> {
  final FocusNode _focus = FocusNode(debugLabel: 'cryptogram-board');

  CryptogramState get _state => widget.session.boardState as CryptogramState;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSessionChanged);
    // Start on the first letter that still needs solving. The board autofocuses
    // for the keyboard, so with nothing selected the first thing a player types
    // would silently do nothing.
    if (_state.selected == null) {
      for (final letter in _state.cipherLetters) {
        if (_state.revealed.contains(letter)) continue;
        if (_state.guesses.containsKey(letter)) continue;
        _state.selected = letter;
        break;
      }
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    _focus.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  bool _setting(GameSetting s) =>
      widget.module.shell.settingValue<bool>(widget.module.id, s);

  void _select(String cipherLetter) {
    if (_state.revealed.contains(cipherLetter)) return;
    setState(() => _state.selected = cipherLetter);
    widget.session.markChanged();
  }

  void _assign(String plain) {
    final cipherLetter = _state.selected;
    if (cipherLetter == null || widget.session.isComplete) return;
    if (_state.revealed.contains(cipherLetter)) return;

    if (_state.guesses[cipherLetter] == plain) {
      _state.guesses.remove(cipherLetter);
    } else {
      // A plaintext letter can only stand for one cipher letter, so taking it
      // frees it from wherever it was. Leaving both would let the player build
      // an impossible reading and wonder why nothing checks out.
      _state.guesses.removeWhere(
        (key, value) => value == plain && !_state.revealed.contains(key),
      );
      _state.guesses[cipherLetter] = plain;
    }

    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
    _advance();
  }

  void _clear() {
    final cipherLetter = _state.selected;
    if (cipherLetter == null) return;
    if (_state.revealed.contains(cipherLetter)) return;
    _state.guesses.remove(cipherLetter);
    widget.session.markChanged();
  }

  /// Moves to the next unsolved cipher letter, so filling in a long text does
  /// not mean tapping back to the grid after every single letter.
  void _advance() {
    final letters = _state.cipherLetters;
    final start = letters.indexOf(_state.selected ?? '');
    for (var i = 1; i <= letters.length; i++) {
      final candidate = letters[(start + i) % letters.length];
      if (!_state.guesses.containsKey(candidate)) {
        setState(() => _state.selected = candidate);
        return;
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      _clear();
      return KeyEventResult.handled;
    }
    final label = key.keyLabel.toLowerCase();
    if (label.length == 1 && alphabet.contains(label)) {
      _assign(label);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final scale = tileScaleFor(
      widget.module.shell
          .settingValue<String>(widget.module.id, tileSizeSetting),
    );

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Space.md),
              child: _buildText(t, scale),
            ),
          ),
          _Keyboard(
            state: _state,
            tokens: t,
            scale: scale,
            onLetter: _assign,
            onClear: _clear,
          ),
        ],
      ),
    );
  }

  Widget _buildText(PuzzleTokens t, double scale) {
    final words = _splitIntoWords(_state.cipherText);
    final showCounts = _setting(CryptogramModule.showFrequencies);
    final flagConflicts = _setting(CryptogramModule.flagConflicts);

    // A plaintext letter used for two different cipher letters is always wrong;
    // showing it is a genuine deduction aid, not a giveaway.
    final duplicates = <String>{};
    if (flagConflicts) {
      final seen = <String, int>{};
      for (final value in _state.guesses.values) {
        seen[value] = (seen[value] ?? 0) + 1;
      }
      duplicates.addAll(seen.entries.where((e) => e.value > 1).map((e) => e.key));
    }

    return Wrap(
      spacing: Space.md,
      runSpacing: Space.md,
      alignment: WrapAlignment.center,
      children: [
        for (final word in words)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final ch in word.split(''))
                _LetterTile(
                  cipherLetter: ch,
                  state: _state,
                  tokens: t,
                  scale: scale,
                  showCount: showCounts,
                  conflicted: duplicates.contains(_state.guesses[ch]),
                  onTap: _select,
                ),
            ],
          ),
      ],
    );
  }

  /// Keeps punctuation attached to the word it belongs to, so a line still
  /// reads naturally when it wraps.
  static List<String> _splitIntoWords(String text) =>
      text.split(' ').where((w) => w.isNotEmpty).toList();
}

class _LetterTile extends StatelessWidget {
  final String cipherLetter;
  final CryptogramState state;
  final PuzzleTokens tokens;
  final double scale;
  final bool showCount;
  final bool conflicted;
  final ValueChanged<String> onTap;

  const _LetterTile({
    required this.cipherLetter,
    required this.state,
    required this.tokens,
    required this.scale,
    required this.showCount,
    required this.conflicted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLetter = alphabet.contains(cipherLetter);
    if (!isLetter) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Text(
          cipherLetter,
          style: Type.cellDigit.copyWith(
            fontSize: 18 * scale,
            color: tokens.textSecondary,
          ),
        ),
      );
    }

    final guess = state.guesses[cipherLetter];
    final selected = state.selected == cipherLetter;
    final given = state.revealed.contains(cipherLetter);

    return GestureDetector(
      key: ValueKey('crypto-tile-$cipherLetter'),
      // Opaque, not the default deferToChild. The tile is a box, a two-pixel
      // gap, and a small label; with deferToChild the gap and the padding are
      // dead space, so a tap aimed at the middle of a letter — which is where
      // people aim — lands on nothing at all.
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(cipherLetter),
      child: Container(
        width: 22 * scale,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 26 * scale,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? tokens.accentMuted
                      : given
                          ? tokens.success.withValues(alpha: 0.14)
                          : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: selected ? tokens.accent : tokens.gridLineStrong,
                      width: selected ? 2 : 1,
                    ),
                  ),
                ),
                child: Text(
                  guess?.toUpperCase() ?? '',
                  style: Type.cellDigit.copyWith(
                    fontSize: 17 * scale,
                    color: conflicted ? tokens.error : tokens.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              showCount
                  ? '${cipherLetter.toUpperCase()}${state.occurrencesOf(cipherLetter)}'
                  : cipherLetter.toUpperCase(),
              style: TextStyle(
                fontSize: 9 * scale,
                color: tokens.textSecondary,
                fontFeatures: Type.tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keyboard extends StatelessWidget {
  final CryptogramState state;
  final PuzzleTokens tokens;
  final double scale;
  final ValueChanged<String> onLetter;
  final VoidCallback onClear;

  const _Keyboard({
    required this.state,
    required this.tokens,
    required this.scale,
    required this.onLetter,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final used = state.usedPlainLetters;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(Space.sm),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (final letter in alphabet.split(''))
              _Key(
                key: ValueKey('crypto-key-$letter'),
                label: letter.toUpperCase(),
                tokens: tokens,
                scale: scale,
                dimmed: used.contains(letter),
                onTap: () => onLetter(letter),
              ),
            _Key(
              key: const ValueKey('crypto-key-clear'),
              label: 'Clear',
              icon: Icons.backspace_outlined,
              tokens: tokens,
              scale: scale,
              dimmed: false,
              onTap: onClear,
            ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  final String label;

  /// Drawn instead of [label] when set. A bare '⌫' renders as nothing in
  /// any face that lacks the glyph, and the app ships no font fallback.
  final IconData? icon;
  final PuzzleTokens tokens;
  final double scale;
  final bool dimmed;
  final VoidCallback onTap;

  const _Key({
    super.key,
    required this.label,
    required this.tokens,
    required this.scale,
    required this.dimmed,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tokens.surfaceRaised,
      borderRadius: Radii.smallAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.smallAll,
        child: Container(
          width: 32 * scale,
          height: 34 * scale,
          decoration: BoxDecoration(
            borderRadius: Radii.smallAll,
            border: Border.all(color: tokens.gridLine),
          ),
          child: Center(
            child: icon != null
                ? Icon(
                    icon,
                    size: 18 * scale,
                    color: dimmed ? tokens.textDisabled : tokens.textPrimary,
                    semanticLabel: label,
                  )
                : Text(
                    label,
                    style: Type.cellDigit.copyWith(
                      fontSize: 15 * scale,
                      color: dimmed ? tokens.textDisabled : tokens.textPrimary,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
