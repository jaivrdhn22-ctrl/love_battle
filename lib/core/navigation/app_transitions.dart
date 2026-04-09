import 'package:flutter/material.dart';

class AppTransitions {
  AppTransitions._();

  static const Duration _softDuration = Duration(milliseconds: 250);
  static const Duration _slideDuration = Duration(milliseconds: 300);
  static const Duration _modalDuration = Duration(milliseconds: 230);

  static const Curve _forwardCurve = Curves.easeOutCubic;
  static const Curve _reverseCurve = Curves.easeInCubic;

  static PageRouteBuilder<T> soft<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionDuration: _softDuration,
      reverseTransitionDuration: _softDuration,
      pageBuilder: (context, animation, secondaryAnimation) {
        return FadeTransition(
          opacity: animation,
          child: RepaintBoundary(
            child: page,
          ),
        );
      },
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: _forwardCurve,
          reverseCurve: _reverseCurve,
        );

        final scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);

        return ScaleTransition(
          scale: scale,
          child: child,
        );
      },
    );
  }

  static PageRouteBuilder<T> slide<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionDuration: _slideDuration,
      reverseTransitionDuration: _slideDuration,
      pageBuilder: (context, animation, secondaryAnimation) {
        return FadeTransition(
          opacity: animation,
          child: RepaintBoundary(
            child: page,
          ),
        );
      },
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: _forwardCurve,
          reverseCurve: _reverseCurve,
        );
        final secondaryCurved = CurvedAnimation(
          parent: secondaryAnimation,
          curve: _forwardCurve,
          reverseCurve: _reverseCurve,
        );

        final position = Tween<Offset>(
          begin: const Offset(1.0, 0),
          end: Offset.zero,
        ).animate(curved);
        final fade = Tween<double>(begin: 0.92, end: 1.0).animate(curved);
        final backgroundDim = Tween<double>(
          begin: 0.0,
          end: 0.05,
        ).animate(secondaryCurved);

        return Stack(
          fit: StackFit.expand,
          children: [
            FadeTransition(
              opacity: fade,
              child: SlideTransition(
                position: position,
                child: child,
              ),
            ),
            IgnorePointer(
              child: FadeTransition(
                opacity: backgroundDim,
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ],
        );
      },
    );
  }

  static PageRouteBuilder<T> modal<T>(Widget page) {
    return PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.25),
      transitionDuration: _modalDuration,
      reverseTransitionDuration: _modalDuration,
      pageBuilder: (context, animation, secondaryAnimation) {
        return FadeTransition(
          opacity: animation,
          child: RepaintBoundary(
            child: page,
          ),
        );
      },
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: _forwardCurve,
          reverseCurve: _reverseCurve,
        );

        final position = Tween<Offset>(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(curved);

        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: position,
            child: child,
          ),
        );
      },
    );
  }

  static PageRouteBuilder<T> fadeSlide<T>(Widget page) => soft(page);

  static PageRouteBuilder<T> transparentModal<T>(Widget page) => modal(page);
}
