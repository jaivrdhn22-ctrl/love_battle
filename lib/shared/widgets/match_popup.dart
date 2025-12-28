import 'package:flutter/material.dart';
import '../../features/soulmate/services/soulmate_service.dart';

class MatchPopup extends StatelessWidget {
  const MatchPopup({
    super.key,
    required this.currentUserPhoto,
    required this.matchedUserPhoto,
    required this.matchedUserName,
    required this.currentUserUid,
    required this.matchedUserUid,
    required this.onStartChat,
    required this.onContinueBrowsing,
  });

  final String currentUserPhoto;
  final String matchedUserPhoto;
  final String matchedUserName;
  final String currentUserUid;
  final String matchedUserUid;
  final VoidCallback onStartChat;
  final VoidCallback onContinueBrowsing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Match title
            Text(
              "It's a Match! 🎉",
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            
            // Profile photos side by side
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ProfilePhotoCircle(
                  photoUrl: currentUserPhoto,
                  size: 80,
                ),
                const SizedBox(width: 16),
                Icon(
                  Icons.favorite_rounded,
                  color: theme.colorScheme.primary,
                  size: 32,
                ),
                const SizedBox(width: 16),
                _ProfilePhotoCircle(
                  photoUrl: matchedUserPhoto,
                  size: 80,
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // Compatibility percentage
            FutureBuilder<int>(
              future: SoulmateService.getCompatibility(currentUserUid, matchedUserUid),
              builder: (context, snapshot) {
                // Show loading or fallback
                final compatibility = snapshot.data ?? 72;
                
                return Column(
                  children: [
                    Text(
                      'Compatibility: $compatibility%',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary,
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (compatibility >= 90) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            color: Colors.orange.shade600,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'This feels special',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            
            // Matched user name
            Text(
              'You and $matchedUserName liked each other!',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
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
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Continue Browsing'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: onStartChat,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Start Chat'),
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

class _ProfilePhotoCircle extends StatelessWidget {
  const _ProfilePhotoCircle({
    required this.photoUrl,
    required this.size,
  });

  final String photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: theme.colorScheme.primary,
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 20),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: photoUrl.isNotEmpty
            ? Image.network(
                photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.person_rounded,
                    size: size * 0.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            : Container(
                color: theme.colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.person_rounded,
                  size: size * 0.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}

