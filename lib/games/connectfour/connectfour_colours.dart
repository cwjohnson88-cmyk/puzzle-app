import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'connectfour_module.dart';

/// Three rows of colour swatches — the board, and each player's coins — sharing
/// one implementation between the lobby and the match's paint sheet. Reads and
/// writes the same settings the global Settings screen does, so a choice made
/// anywhere sticks.
///
/// The two coins are kept distinct by SWAPPING, not by disabling: picking the
/// colour the other player holds hands them yours. Every swatch therefore always
/// previews its true, selectable colour — a dimmed "taken" swatch used to render
/// as a different apparent colour over the dark theme's near-black background.
///
/// [aiLabels] switches the coin captions between "Your coins / Opponent coins"
/// (playing the computer) and "Player 1 / Player 2 coins" (pass-and-play).
class ConnectFourColourPicker extends StatefulWidget {
  final ConnectFourModule module;
  final bool aiLabels;

  /// Fired after any change, so a parent can repaint its own board preview.
  final VoidCallback? onChanged;

  const ConnectFourColourPicker({
    super.key,
    required this.module,
    required this.aiLabels,
    this.onChanged,
  });

  @override
  State<ConnectFourColourPicker> createState() =>
      _ConnectFourColourPickerState();
}

class _ConnectFourColourPickerState extends State<ConnectFourColourPicker> {
  ConnectFourModule get _m => widget.module;

  String get _boardName =>
      _m.shell.settingValue<String>(_m.id, ConnectFourModule.boardColour);
  String get _coinOneName =>
      _m.shell.settingValue<String>(_m.id, ConnectFourModule.coinOne);
  String get _coinTwoName =>
      _m.shell.settingValue<String>(_m.id, ConnectFourModule.coinTwo);

  Future<void> _write(GameSetting setting, String name) =>
      _m.shell.setSettingValue(_m.id, setting, name);

  Future<void> _setBoard(String name) async {
    await _write(ConnectFourModule.boardColour, name);
    _done();
  }

  Future<void> _setCoin(bool first, String name) async {
    final mine = first ? _coinOneName : _coinTwoName;
    final other = first ? _coinTwoName : _coinOneName;
    if (name == mine) return;
    if (name == other) {
      // Hand the other player our current colour, so the two stay distinct.
      await _write(
          first ? ConnectFourModule.coinTwo : ConnectFourModule.coinOne, mine);
    }
    await _write(
        first ? ConnectFourModule.coinOne : ConnectFourModule.coinTwo, name);
    _done();
  }

  void _done() {
    if (mounted) setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _section(
          t,
          'Board',
          [
            for (final b in ConnectFourModule.boardColours)
              _SwatchData(b.name, b.color, selected: b.name == _boardName),
          ],
          _setBoard,
        ),
        _section(
          t,
          widget.aiLabels ? 'Your coins' : 'Player 1 coins',
          [
            for (final c in ConnectFourModule.coinColours)
              _SwatchData(c.name, c.color, selected: c.name == _coinOneName),
          ],
          (name) => _setCoin(true, name),
        ),
        _section(
          t,
          widget.aiLabels ? 'Opponent coins' : 'Player 2 coins',
          [
            for (final c in ConnectFourModule.coinColours)
              _SwatchData(c.name, c.color, selected: c.name == _coinTwoName),
          ],
          (name) => _setCoin(false, name),
        ),
      ],
    );
  }

  Widget _section(
    PuzzleTokens t,
    String title,
    List<_SwatchData> swatches,
    ValueChanged<String> onPick,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Type.statLabel.copyWith(color: t.textSecondary)),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final s in swatches)
                _Swatch(
                  data: s,
                  ringColor: t.textPrimary,
                  onTap: () => onPick(s.name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SwatchData {
  final String name;
  final Color color;
  final bool selected;
  const _SwatchData(this.name, this.color, {required this.selected});
}

class _Swatch extends StatelessWidget {
  final _SwatchData data;
  final Color ringColor;
  final VoidCallback onTap;

  const _Swatch({
    required this.data,
    required this.ringColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const size = 44.0;
    return Semantics(
      button: true,
      selected: data.selected,
      label: data.name,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: data.color,
            shape: BoxShape.circle,
            // A darker rim on the unselected swatches too, so a pale colour
            // (Gold, Silver) does not vanish on the light sheet.
            border: Border.all(
              color: data.selected
                  ? ringColor
                  : Color.alphaBlend(const Color(0x59000000), data.color),
              width: data.selected ? 3 : 1.5,
            ),
          ),
          child: data.selected
              ? Icon(
                  Icons.check,
                  size: 22,
                  color: HSLColor.fromColor(data.color).lightness > 0.6
                      ? Colors.black
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}
