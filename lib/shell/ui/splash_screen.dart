import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../theme/tokens.dart';
import 'home_screen.dart';

/// The launch screen: "Practical Path presents / Puzzle & Game Pack" over a big
/// picture of the quilt. Shown for a beat on cold start, then it dissolves into
/// the home grid.
///
/// It is a committed single look — a deep ink ground, not the themed surface —
/// and the native launch window ([_bg] in styles.xml) is the SAME colour, so
/// tapping the icon opens straight into this with no white flash. This is the
/// one place §10's "colours from PuzzleTokens" is relaxed, on purpose: a splash
/// is a fixed brand moment, not a play surface.
///
/// It carries no logic and touches no services — pure chrome — so it can go up
/// on the very first frame while the shell wires up behind it. Under reduce
/// motion (§3.5) it appears fully settled and steps to home almost at once.
const Color _bg = Color(0xFF0F1424);
const Color _eyebrow = Color(0xFF8B95AF);
const Color _title = Color(0xFFF6F8FC);

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// The launch screen sits in front of every screen the widget tests drive, so
  /// `test/flutter_test_config.dart` sets this to [Duration.zero] and the splash
  /// hands off to home on the first `pumpAndSettle` instead of holding. Null in
  /// production, where the real beat plays.
  static Duration? debugHoldOverride;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro;
  late final Animation<double> _fade;
  late final Animation<double> _rise;
  late final Animation<double> _scale;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0, 0.75, curve: Motion.enterC),
    );
    _rise = Tween<double>(begin: 18, end: 0).animate(_fade);
    // The quilt eases up to size — a calm settle, no bounce (§3, overshoot cap).
    _scale = Tween<double>(begin: 0.90, end: 1).animate(
      CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = Motion.reduced(context);
    if (reduced) {
      _intro.value = 1;
    } else if (_intro.status == AnimationStatus.dismissed) {
      _intro.forward();
    }
    // Hold on screen for four seconds, then hand off to home.
    _timer ??= Timer(
      SplashScreen.debugHoldOverride ??
          Duration(milliseconds: reduced ? 350 : 4000),
      _goHome,
    );
  }

  void _goHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration:
            Duration(milliseconds: Motion.reduced(context) ? 0 : 550),
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shortest = MediaQuery.of(context).size.shortestSide;
    final quilt = (shortest * 0.72).clamp(230.0, 420.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Center(
            child: AnimatedBuilder(
              animation: _intro,
              builder: (context, _) => Opacity(
                opacity: _fade.value.clamp(0.0, 1.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.translate(
                      offset: Offset(0, _rise.value),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'PRACTICAL PATH',
                                  style: TextStyle(
                                    fontFamily: Type.family,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    letterSpacing: 2.8,
                                    color: _eyebrow,
                                  ),
                                ),
                                TextSpan(
                                  text: '   presents',
                                  style: TextStyle(
                                    fontFamily: Type.family,
                                    fontWeight: FontWeight.w400,
                                    fontStyle: FontStyle.italic,
                                    fontSize: 13.5,
                                    letterSpacing: 0.4,
                                    color: _eyebrow,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: Space.sm),
                          Text(
                            'Puzzle & Game Pack',
                            textAlign: TextAlign.center,
                            style: Type.display.copyWith(
                              color: _title,
                              fontSize: 33,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: quilt * 0.16),
                    Transform.scale(
                      scale: _scale.value,
                      child: _Quilt(size: quilt),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app icon shown big on the dark ground, grounded by one soft shadow.
class _Quilt extends StatelessWidget {
  final double size;

  const _Quilt({required this.size});

  @override
  Widget build(BuildContext context) {
    // Matches the icon's own rounded-square radius (54 of 240 = the launcher
    // mask radius), so the card reads as the app icon shown large.
    final radius = BorderRadius.circular(size * 0.225);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.45),
            blurRadius: 44,
            spreadRadius: -6,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/branding/quilt.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
