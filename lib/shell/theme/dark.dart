import 'package:flutter/material.dart';

import 'light.dart' show buildTheme;
import 'tokens.dart';

PuzzleTokens darkTokens(Color accent) => PuzzleTokens(
      surface: const Color(0xFF121212),
      surfaceRaised: const Color(0xFF1E1E20),
      board: const Color(0xFF16161A),
      gridLine: const Color(0xFF34343A),
      gridLineStrong: const Color(0xFF6E6E78),
      cellFilled: const Color(0xFFECECEE),
      cellEmpty: const Color(0xFF16161A),
      textPrimary: const Color(0xFFECECEE),
      textSecondary: const Color(0xFFA6A6AC),
      textDisabled: const Color(0xFF6E6E74),
      accent: accent,
      accentMuted: accent.withValues(alpha: 0.20),
      error: const Color(0xFFF2938C),
      success: const Color(0xFF7CC894),
    );

ThemeData darkTheme(Color accent) =>
    buildTheme(darkTokens(accent), Brightness.dark);
