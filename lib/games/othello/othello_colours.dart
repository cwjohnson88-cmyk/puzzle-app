import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'othello_module.dart';

/// The felt colour and each player's disc colour, as three rows of swatches,
/// shared by the lobby and the match's paint sheet. The two discs are kept
/// distinct by SWAPPING, not by disabling, so every swatch always previews its
/// true colour in either theme.
class OthelloColourPicker extends StatefulWidget {
  final OthelloModule module;
  final bool aiLabels;
  final VoidCallback? onChanged;

  const OthelloColourPicker({
    super.key,
    required this.module,
    required this.aiLabels,
    this.onChanged,
  });

  @override
  State<OthelloColourPicker> createState() => _OthelloColourPickerState();
}

class _OthelloColourPickerState extends State<OthelloColourPicker> {
  OthelloModule get _m => widget.module;

  String get _felt =>
      _m.shell.settingValue<String>(_m.id, OthelloModule.feltColour);
  String get _one =>
      _m.shell.settingValue<String>(_m.id, OthelloModule.discOne);
  String get _two =>
      _m.shell.settingValue<String>(_m.id, OthelloModule.discTwo);

  Future<void> _write(GameSetting s, String name) =>
      _m.shell.setSettingValue(_m.id, s, name);

  Future<void> _setFelt(String name) async {
    await _write(OthelloModule.feltColour, name);
    _done();
  }

  Future<void> _setDisc(bool first, String name) async {
    final mine = first ? _one : _two;
    final other = first ? _two : _one;
    if (name == mine) return;
    if (name == other) {
      await _write(first ? OthelloModule.discTwo : OthelloModule.discOne, mine);
    }
    await _write(first ? OthelloModule.discOne : OthelloModule.discTwo, name);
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
            for (final f in OthelloModule.feltColours)
              _SwatchData(f.name, f.color, selected: f.name == _felt),
          ],
          _setFelt,
        ),
        _section(
          t,
          widget.aiLabels ? 'Your discs' : 'Player 1 discs',
          [
            for (final d in OthelloModule.discColours)
              _SwatchData(d.name, d.color, selected: d.name == _one),
          ],
          (name) => _setDisc(true, name),
        ),
        _section(
          t,
          widget.aiLabels ? 'Opponent discs' : 'Player 2 discs',
          [
            for (final d in OthelloModule.discColours)
              _SwatchData(d.name, d.color, selected: d.name == _two),
          ],
          (name) => _setDisc(false, name),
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
                _Swatch(data: s, ringColor: t.textPrimary,
                    onTap: () => onPick(s.name)),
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
            // (Ivory) does not vanish on the light sheet.
            border: Border.all(
              color: data.selected
                  ? ringColor
                  : Color.alphaBlend(const Color(0x59000000), data.color),
              width: data.selected ? 3 : 1.5,
            ),
          ),
          child: data.selected
              ? Icon(Icons.check,
                  size: 22,
                  color: HSLColor.fromColor(data.color).lightness > 0.6
                      ? Colors.black
                      : Colors.white)
              : null,
        ),
      ),
    );
  }
}
