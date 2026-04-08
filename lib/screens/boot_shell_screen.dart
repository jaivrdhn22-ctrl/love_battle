import 'package:flutter/material.dart';

class BootShellScreen extends StatefulWidget {
  final VoidCallback? onComplete;

  const BootShellScreen({super.key, this.onComplete});

  @override
  State<BootShellScreen> createState() => _BootShellScreenState();
}

class _BootShellScreenState extends State<BootShellScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;
  late final Animation<double> _pulseOpacity;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _pulseScale = TweenSequence<double>([
      // Strong first beat
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 18,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 0.96)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 12,
      ),
      // Softer rebound beat
      TweenSequenceItem(
        tween: Tween(begin: 0.96, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 50,
      ),
    ]).animate(_pulseController);

    _pulseOpacity = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );

    _pulseController.repeat();
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) {
        widget.onComplete?.call();
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final logoSize = size.height * 0.28;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Background gradient: very subtle top→bottom depth shift.
    // On light mode we keep it near-white so the gradient is imperceptible
    // but the Scaffold's background is still consistent.
    final gradientColors = isDark
        ? [const Color(0xFF0F0F14), const Color(0xFF0A0A0F)]
        : [const Color(0xFFFFFFFF), const Color(0xFFF5F5F8)];

    return Scaffold(
      // Transparent so the Container gradient shows through fully
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Center(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                return Opacity(
                  opacity: _pulseOpacity.value,
                  child: Transform.scale(
                    scale: _pulseScale.value,
                    child: Image.asset(
                      'assets/images/meu_logo.png',
                      width: logoSize,
                      height: logoSize,
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}