import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'notejar_module.dart';

class NoteJarBoard extends StatefulWidget {
  final NoteJarModule module;
  final GameSession session;

  const NoteJarBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<NoteJarBoard> createState() => _NoteJarBoardState();
}

class _NoteJarBoardState extends State<NoteJarBoard> {
  late final TextEditingController _controller;

  NoteState get _state => widget.session.boardState as NoteState;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _state.text);
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    _controller.dispose();
    super.dispose();
  }

  /// A hint rewrites the board underneath us, so pull the text back in.
  void _onSessionChanged() {
    if (!mounted) return;
    if (_controller.text != _state.text) {
      _controller.value = TextEditingValue(
        text: _state.text,
        selection: TextSelection.collapsed(offset: _state.text.length),
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final module = widget.module;
    final mono =
        module.shell.settingValue<bool>(module.id, module.settings.first);

    return Padding(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.session.label ?? 'Note',
            style: TextStyle(
              fontSize: 12,
              color: t.textSecondary,
            ),
          ),
          const SizedBox(height: Space.sm),
          Expanded(
            child: TextField(
              controller: _controller,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: TextStyle(
                color: t.textPrimary,
                fontFamily: mono ? 'monospace' : Type.family,
              ),
              decoration: InputDecoration(
                hintText: 'Type anything. It autosaves.',
                hintStyle: TextStyle(color: t.textDisabled),
                filled: true,
                fillColor: t.surfaceRaised,
                border: OutlineInputBorder(
                  borderRadius: Radii.mediumAll,
                  borderSide: BorderSide(color: t.gridLine),
                ),
              ),
              onChanged: (v) {
                _state.text = v;
                widget.session.markChanged();
              },
            ),
          ),
        ],
      ),
    );
  }
}
