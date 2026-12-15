import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart' show AppStartupHelper;
import '../services/language_notifier.dart';

/// Premium splash: theme-aware gradient background (light / dark), logo in a
/// rounded tile with soft glow, staggered title + progress + footer, then a
/// fade into AppStartupHelper (LoginPage or NavigationShell).
class SplashPage extends StatefulWidget {
  const SplashPage({Key? key}) : super(key: key);

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  // ---- Tweak these ----
  static const String _logoAsset = 'assets/logo.png';
  static const String _footerText = 'from MindSpace NLP';
  static const Color _brandBlue = Color(0xFF0B4093);
  static const Color _brandLight = Color(0xFF0096D6);
  static const Duration _splashDuration = Duration(milliseconds: 2600);
  static const Duration _holdAtEnd = Duration(milliseconds: 250);
  // ---------------------

  late final AnimationController _controller;
  late final Animation<double> _glowFade;
  late final Animation<double> _glowScale;
  late final Animation<double> _tileFade;
  late final Animation<double> _tileScale;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _barFade;
  late final Animation<double> _progress;
  late final Animation<double> _footerFade;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _splashDuration);

    Animation<double> iv(double a, double b, Curve c) => CurvedAnimation(
          parent: _controller,
          curve: Interval(a, b, curve: c),
        );

    _glowFade = iv(0.0, 0.5, Curves.easeOut);
    _glowScale = Tween<double>(begin: 0.6, end: 1.0)
        .animate(iv(0.0, 0.7, Curves.easeOutCubic));

    _tileFade = iv(0.05, 0.40, Curves.easeOut);
    _tileScale = Tween<double>(begin: 0.8, end: 1.0)
        .animate(iv(0.05, 0.55, Curves.easeOutBack));

    _titleFade = iv(0.35, 0.65, Curves.easeOut);
    _titleSlide = Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero)
        .animate(iv(0.35, 0.70, Curves.easeOutCubic));

    _barFade = iv(0.50, 0.70, Curves.easeOut);
    _progress = iv(0.45, 1.0, Curves.easeInOut);

    _footerFade = iv(0.55, 0.85, Curves.easeOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    // Load the logo before animating so it never pops in.
    precacheImage(const AssetImage(_logoAsset), context).whenComplete(_run);
  }

  Future<void> _run() async {
    if (!mounted) return;
    await _controller.forward();
    await Future.delayed(_holdAtEnd);
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const AppStartupHelper(),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildLogo(bool isDark, double tileSize) {
    final radius = tileSize * 0.26;
    final glowSize = tileSize * 2.4;

    final shadows = isDark
        ? [
            BoxShadow(
              color: _brandLight.withAlpha(90),
              blurRadius: 60,
              spreadRadius: 2,
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x1F0B4093),
              blurRadius: 40,
              offset: Offset(0, 16),
            ),
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ];

    return SizedBox(
      width: tileSize,
      height: tileSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Soft glow behind the tile
          OverflowBox(
            maxWidth: glowSize,
            maxHeight: glowSize,
            child: FadeTransition(
              opacity: _glowFade,
              child: ScaleTransition(
                scale: _glowScale,
                child: Container(
                  width: glowSize,
                  height: glowSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _brandLight.withAlpha(isDark ? 70 : 45),
                        _brandLight.withAlpha(0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Logo tile (white, because logo.png has a white background)
          FadeTransition(
            opacity: _tileFade,
            child: ScaleTransition(
              scale: _tileScale,
              child: Container(
                width: tileSize,
                height: tileSize,
                padding: EdgeInsets.all(tileSize * 0.04),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(radius),
                  boxShadow: shadows,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius * 0.8),
                  child: Image.asset(_logoAsset, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Follows the app theme (and the device when theme mode is "system").
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileSize =
        (MediaQuery.of(context).size.shortestSide * 0.42).clamp(140.0, 200.0).toDouble();

    final bgColors = isDark
        ? const [Color(0xFF0C1526), Color(0xFF05080F)]
        : const [Colors.white, Color(0xFFEAF3FC)];
    final titleColor = isDark ? Colors.white : const Color(0xFF0B2A5B);
    final subtleColor = isDark ? Colors.white54 : Colors.black45;
    final trackColor =
        isDark ? Colors.white.withAlpha(25) : const Color(0xFFDCE8F5);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgColors,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLogo(isDark, tileSize),
                    const SizedBox(height: 40),
                    FadeTransition(
                      opacity: _titleFade,
                      child: SlideTransition(
                        position: _titleSlide,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            LanguageNotifier.translate('title'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                              color: titleColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    FadeTransition(
                      opacity: _barFade,
                      child: Container(
                        width: 120,
                        height: 3,
                        decoration: BoxDecoration(
                          color: trackColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: AnimatedBuilder(
                          animation: _progress,
                          builder: (_, __) => Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor:
                                  _progress.value.clamp(0.0, 1.0).toDouble(),
                              heightFactor: 1.0,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [_brandLight, _brandBlue],
                                  ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: FadeTransition(
                      opacity: _footerFade,
                      child: Text(
                        _footerText,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.0,
                          color: subtleColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}