import 'package:flutter/material.dart';

import 'light.dart' show buildTheme;
import 'tokens.dart';

PuzzleTokens darkTokens(Color accent) => PuzzleTokens(
      surface: const Color(0xFF121212),
      surfaceRaised: const Color(0xFF1E1E20),
      board: const Color(0xFF16161A),
      gridLine: const Color(0xFF34343A),
      gridLineStrong: const Color(0xFF6E6E78),
      clueWall: const Color(0xFF4A4A52),
      cellFilled: const Color(0xFFECECEE),
      cellEmpty: const Color(0xFF16161A),
      textPrimary: const Color(0xFFECECEE),
      textSecondary: const Color(0xFFA6A6AC),
      textDisabled: const Color(0xFF6E6E74),
      accent: accent,
      accentMuted: accent.withValues(alpha: 0.20),
      error: const Color(0xFFF2938C),
      success: const Color(0xFF7CC894),
      // §2.5 bimodal rule, dark half. Measured against board #16161A, not
      // against surface - the wash is drawn on the board.
      peerWash: const Color(0xFF1D1F26), // 1.10:1 on #16161A
      pressWash: const Color(0xFF212430), // 1.17:1 on #16161A
      starFilled: const Color(0xFFF5C24A), // 11.33:1 on #121212
      starEmpty: const Color(0xFF43434C), // 1.91:1 on #121212
      celebrationCard: const Color(0xFF1E1E20),
      chromeShadow: const Color(0x8A000000),
      successSurface: const Color(0xFF16281D), // 1.21:1 on #121212
      onSuccessSurface: const Color(0xFF7CC894), // 7.78:1 on successSurface
      scrim: const Color(0xB3000000),
    );

ThemeData darkTheme(Color accent) =>
    buildTheme(darkTokens(accent), Brightness.dark);
