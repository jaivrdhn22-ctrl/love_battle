import 'package:flutter/material.dart';

/// Special premium popup shown when compatibility >= 90%
/// Creates an emotional, celebratory experience for soulmate matches
class SoulmatePopup extends StatelessWidget {
  const SoulmatePopup({
    super.key,
    required this.currentUserPhoto,
    required this.matchedUserPhoto,
    required this.matchedUserName,
    required this.compatibility,
    required this.onStartChat,
    required this.onContinueBrowsing,
  });

  final String currentUserPhoto;
  final String matchedUserPhoto;
  final String matchedUserName;
  final int compatibility;
  final VoidCallback onStartChat;
  final VoidCallback onContinueBrowsing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    // Premium pink/romantic color scheme
    final pinkPrimary = const Color(0xFFE91E63);
    final pinkSecondary = const Color(0xFFF8BBD0);
    final pinkAccent = const Color(0xFFFF6B9D);
    
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              pinkSecondary.withValues(alpha: 0.3),
            ],
          ),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: pinkPrimary.withValues(alpha: 0.3),
              blurRadius: 30,
              spreadRadius: 5,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Big emotional headline
            Text(
              "🔥 Your Soulmate Is Here ❤️",
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: pinkPrimary,
                letterSpacing: -0.5,
                fontSize: 26,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            
            // Profile photos with premium styling
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _SoulmateProfilePhoto(
                  photoUrl: currentUserPhoto,
                  size: 100,
                  glowColor: pinkPrimary,
                ),
                const SizedBox(width: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [pinkPrimary, pinkAccent],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: pinkPrimary.withValues(alpha: 0.5),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 20),
                _SoulmateProfilePhoto(
                  photoUrl: matchedUserPhoto,
                  size: 100,
                  glowColor: pinkPrimary,
                ),
              ],
            ),
            const SizedBox(height: 32),
            
            // Bold compatibility text
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [pinkPrimary, pinkAccent],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: pinkPrimary.withValues(alpha: 0.4),
                    blurRadius: 15,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Text(
                'Compatibility: $compatibility%',
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.5,
                  fontSize: 28,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            
            // Emotional sub-text
            Text(
              "Based on deep personality alignment, this feels special.",
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            
            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onContinueBrowsing,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: pinkPrimary, width: 2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Continue Browsing',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: pinkPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: onStartChat,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: pinkPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                    ),
                    child: const Text(
                      'Start Chat',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SoulmateProfilePhoto extends StatelessWidget {
  const _SoulmateProfilePhoto({
    required this.photoUrl,
    required this.size,
    required this.glowColor,
  });

  final String photoUrl;
  final double size;
  final Color glowColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: glowColor,
          width: 4,
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.6),
            blurRadius: 20,
            spreadRadius: 3,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipOval(
        child: photoUrl.isNotEmpty
            ? Image.network(
                photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        glowColor.withValues(alpha: 0.2),
                        glowColor.withValues(alpha: 0.1),
                      ],
                    ),
                  ),
                  child: Icon(
                    Icons.person_rounded,
                    size: size * 0.5,
                    color: glowColor,
                  ),
                ),
              )
            : Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      glowColor.withValues(alpha: 0.2),
                      glowColor.withValues(alpha: 0.1),
                    ],
                  ),
                ),
                child: Icon(
                  Icons.person_rounded,
                  size: size * 0.5,
                  color: glowColor,
                ),
              ),
      ),
    );
  }
}

