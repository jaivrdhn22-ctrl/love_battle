import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:love_battle/features/chats/screens/khat_compose_screen.dart';
import 'package:love_battle/features/chats/screens/khat_request_screen.dart';

/// Premium floating modal presentation for Khat flows.
///
/// Presents compose / request content as a ~65% height sheet with blurred
/// backdrop — keeps the underlying screen partially visible.
Future<T?> showKhatModalSheet<T>({
  required BuildContext context,
  required Widget child,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Dismiss Khat',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 520),
    pageBuilder: (ctx, animation, secondaryAnimation) {
      return _KhatModalFrame(
        animation: animation,
        barrierDismissible: barrierDismissible,
        child: child,
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return child;
    },
  );
}

/// Opens [KhatComposeScreen] as a premium modal sheet.
Future<String?> showKhatComposeModal(
  BuildContext context, {
  required String recipientName,
  String? recipientPhotoUrl,
}) {
  return showKhatModalSheet<String>(
    context: context,
    barrierDismissible: false,
    child: KhatComposeScreen(
      recipientName: recipientName,
      recipientPhotoUrl: recipientPhotoUrl,
      embedInModal: true,
    ),
  );
}

/// Opens [KhatRequestScreen] as a premium modal sheet.
Future<void> showKhatRequestModal(
  BuildContext context, {
  required KhatRequest request,
  VoidCallback? onAccept,
  VoidCallback? onIgnore,
}) {
  return showKhatModalSheet<void>(
    context: context,
    child: KhatRequestScreen(
      request: request,
      onAccept: onAccept,
      onIgnore: onIgnore,
      embedInModal: true,
    ),
  );
}

class _KhatModalFrame extends StatelessWidget {
  const _KhatModalFrame({
    required this.animation,
    required this.child,
    required this.barrierDismissible,
  });

  final Animation<double> animation;
  final Widget child;
  final bool barrierDismissible;

  static const double _heightFactor = 0.65;
  static const double _cornerRadius = 28;
  static const double _blurSigma = 18;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    

    final sheetHeight = mq.size.height * _heightFactor;
    final horizontalMargin = mq.size.width > 600 ? 48.0 : 16.0;
    final bottomPadding = mq.padding.bottom + 10;

    final backdropFade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );
    final sheetAnim = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    final sheetSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(sheetAnim);
    final sheetScale = Tween<double>(begin: 0.94, end: 1.0).animate(sheetAnim);

    final overlayColor = isDark
        ? Colors.black.withValues(alpha: 0.58)
        : Colors.black.withValues(alpha: 0.42);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: backdropFade,
            child: GestureDetector(
              onTap: barrierDismissible
                  ? () => Navigator.of(context).pop()
                  : null,
              behavior: HitTestBehavior.opaque,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: _blurSigma,
                  sigmaY: _blurSigma,
                ),
                child: Container(color: overlayColor),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SlideTransition(
              position: sheetSlide,
              child: ScaleTransition(
                scale: sheetScale,
                alignment: Alignment.bottomCenter,
                child: AnimatedPadding(
                  // Slightly faster duration and a smoother curve for a rigid feel
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.fastOutSlowIn,
                  padding: EdgeInsets.fromLTRB(
                    horizontalMargin,
                    0,
                    horizontalMargin,
                    bottomPadding + mq.viewInsets.bottom,
                  ),
                  child: SizedBox(
                    height: sheetHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(_cornerRadius),
                        border: Border.all(
                          color: Colors.white
                              .withValues(alpha: isDark ? 0.14 : 0.22),
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFE8709A)
                                .withValues(alpha: isDark ? 0.22 : 0.18),
                            blurRadius: 48,
                            spreadRadius: -8,
                            offset: const Offset(0, 18),
                          ),
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.55 : 0.28),
                            blurRadius: 32,
                            spreadRadius: -4,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(_cornerRadius),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            child,
                            Positioned(
                              top: 10,
                              left: 0,
                              right: 0,
                              child: IgnorePointer(
                                child: Center(
                                  child: Container(
                                    width: 38,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: Colors.white
                                          .withValues(alpha: 0.28),
                                      borderRadius:
                                          BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
