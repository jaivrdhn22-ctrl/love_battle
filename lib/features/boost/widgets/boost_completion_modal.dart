import 'dart:ui';

import 'package:flutter/material.dart';

import '../models/boost_completed_session.dart';
import '../services/boost_session_storage.dart';

/// Cinematic premium summary — not a system alert.
Future<void> showBoostCompletionModal(
  BuildContext context,
  BoostCompletedSession session,
) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Boost complete',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (ctx, anim1, anim2) {
      return _BoostCompletionBody(session: session);
    },
    transitionBuilder: (context, anim, secondary, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _BoostCompletionBody extends StatelessWidget {
  const _BoostCompletionBody({required this.session});

  final BoostCompletedSession session;

  String _plural(int n, String one, String many) {
    if (n == 1) return one;
    return many;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxW = mq.size.width.clamp(0.0, 360.0);

    return Center(
      child: Material(
        color: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              width: maxW - 36,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: const Color(0xFFFFB8E8).withValues(alpha: 0.45),
                  width: 1.2,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFFFFF5FB).withValues(alpha: 0.94),
                    const Color(0xFFF0E8FF).withValues(alpha: 0.92),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF8AD8).withValues(alpha: 0.35),
                    blurRadius: 36,
                    spreadRadius: -4,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: const Color(0xFFB794F6).withValues(alpha: 0.22),
                    blurRadius: 28,
                    spreadRadius: -6,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Your Boost Finished 🚀',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: mq.size.width < 360 ? 19 : 21,
                      letterSpacing: -0.4,
                      height: 1.15,
                      color: const Color(0xFF1A1028),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SummaryLine(
                    text:
                        '+${session.impressions} ${_plural(session.impressions, 'profile view', 'profile views')}',
                  ),
                  const SizedBox(height: 8),
                  _SummaryLine(
                    text:
                        '+${session.likes} ${_plural(session.likes, 'new like', 'new likes')}',
                  ),
                  const SizedBox(height: 8),
                  _SummaryLine(
                    text:
                        '+${session.matches} ${_plural(session.matches, 'new match', 'new matches')}',
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Your profile reached more people during boost.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      height: 1.35,
                      color: const Color(0xFF4A3A5C).withValues(alpha: 0.82),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color(0xFFFF8AD8),
                            Color(0xFFE8B4FF),
                            Color(0xFFC9A7FF),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF8AD8)
                                .withValues(alpha: 0.42),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            await BoostSessionStorage.instance
                                .clearCompletionPending();
                            if (context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Center(
                              child: Text(
                                'OK',
                                style: TextStyle(
                                  color: Color(0xFF2D1B3D),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  letterSpacing: 0.6,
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
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 15,
        letterSpacing: -0.2,
        height: 1.2,
        color: Color(0xFF2D1B3D),
      ),
    );
  }
}
