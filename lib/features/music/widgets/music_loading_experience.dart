import 'dart:async';

import 'package:flutter/material.dart';

class MusicLoadingExperience extends StatefulWidget {
  const MusicLoadingExperience({super.key});

  @override
  State<MusicLoadingExperience> createState() => _MusicLoadingExperienceState();
}

class _MusicLoadingExperienceState extends State<MusicLoadingExperience> {
  static const List<String> _messages = [
    'Your vibe is becoming part of your story… 🎵',
    'This song will speak before you do…',
    'Music makes your profile unforgettable.',
    'Crafting your musical identity…',
    'Let them feel you before they meet you.',
  ];

  Timer? _messageTimer;
  int _currentMessageIndex = 0;

  @override
  void initState() {
    super.initState();
    _messageTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      setState(() {
        _currentMessageIndex = (_currentMessageIndex + 1) % _messages.length;
      });
    });
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accentColor = colorScheme.secondary == colorScheme.onSecondary
        ? Colors.pinkAccent
        : colorScheme.secondary;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.music_note_rounded,
                    size: 36,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 26),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: Text(
                    _messages[_currentMessageIndex],
                    key: ValueKey(_currentMessageIndex),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.86),
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
                const SizedBox(height: 24),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    color: accentColor,
                    backgroundColor: accentColor.withOpacity(0.18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
