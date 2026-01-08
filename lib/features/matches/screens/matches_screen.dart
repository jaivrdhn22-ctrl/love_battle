import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart' show AppThemeKit;
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/banners.dart';
import '../../soulmate/widgets/soulmate_game_card_interest.dart';
import '../../soulmate/services/soulmate_service.dart';
import '../../soulmate/services/soulmate_guess_service.dart';
import '../../soulmate/services/soulmate_game_availability_service.dart';
import '../../chats/screens/chat_detail_screen.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final SoulmateGuessService _guessService = SoulmateGuessService();
  final SoulmateGameAvailabilityService _availabilityService = SoulmateGameAvailabilityService();
  
  int _soulmateCount = 0;
  bool _gamePrepared = false;
  bool _isLoadingGameState = true;
  bool _gamePlayed = false;
  
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _usersListener;

  @override
  void initState() {
    super.initState();
    _loadUserFlags();
    _startNewUserListener();
    _loadGameState();
    
    // Periodically check game state
    Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) {
        _loadGameState();
      }
    });
  }

  Future<void> _loadGameState() async {
    try {
      // SOURCE OF TRUTH: Soulmate count is independent of game readiness
      // Count all users with compatibility >= 90%
      final soulmateCount = await _availabilityService.getSoulmateCount();
      
      // Game readiness: Check if prepareGameData() can succeed
      // This is separate from soulmate eligibility
      bool gamePrepared = false;
      if (soulmateCount > 0) {
        // Only check game preparation if soulmates exist
        // Try to prepare game data to see if it succeeds
        final gameData = await _guessService.prepareGameData();
        gamePrepared = gameData != null && gameData.length == 5;
      }
      
      // Check if game was already played for current soulmate set
      bool gamePlayed = false;
      if (soulmateCount > 0) {
        try {
          // Check if game is eligible to play
          // If soulmates exist but game is not eligible, it means game was already played
          final isEligible = await _guessService.isEligible();
          gamePlayed = !isEligible;
        } catch (_) {
          // Fail-safe: assume not played
          gamePlayed = false;
        }
      }
      
      if (mounted) {
        setState(() {
          _soulmateCount = soulmateCount;
          _gamePrepared = gamePrepared;
          _gamePlayed = gamePlayed;
          _isLoadingGameState = false;
        });
      }
    } catch (e) {
      // On error, keep soulmate count but reset game state
      // Soulmate count should remain stable even if game prep fails
      if (mounted) {
        setState(() {
          // Don't reset soulmate count on error - it's independent
          _gamePrepared = false;
          _gamePlayed = false;
          _isLoadingGameState = false;
        });
      }
    }
  }

  void _handleGameCardTap() {
    // CTA VISIBILITY RULES (STRICT):
    // - If X == 0: NO CTA (should not reach here, but fail-safe)
    // - If X > 0 AND prepareGameData() == true: show ONLY purple CTA -> open game
    // - If X > 0 AND prepareGameData() == false: show ONLY pink CTA -> show message
    
    final hasSoulmates = _soulmateCount > 0;
    final isGamePrepared = _gamePrepared;
    final isGameAvailable = hasSoulmates && isGamePrepared && !_gamePlayed;
    
    if (isGameAvailable) {
      // STATE 1: Purple CTA - Direct navigation to game
      Navigator.pushNamed(context, AppRoutes.soulmateGuessGame);
    } else if (hasSoulmates) {
      // STATE 2: Pink CTA - Game not ready, show message
      // Pink CTA must NEVER open a game
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            'No rare destiny found — keep swiping.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
    // If hasSoulmates == false, no CTA should be shown (handled in UI)
  }

  @override
  void dispose() {
    _usersListener?.cancel();
    super.dispose();
  }

  /// Listen for new user joins to detect new 90%+ compatible users
  /// When a new user with >= 90% compatibility joins, refresh soulmate count
  /// DO NOT write soulmate count to Firestore - it's a derived, read-only value
  void _startNewUserListener() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData == null) return;

      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return;

      // Determine opposite gender
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';

      // Listen to users collection filtered by opposite gender and verified
      _usersListener = FirebaseFirestore.instance
          .collection('users')
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .snapshots()
          .listen((snapshot) async {
        // Only process new documents (added)
        for (var change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final newUserDoc = change.doc;
            final newUserUid = newUserDoc.id;
            
            // Get current user UID
            final currentUid = _userService.currentUserDoc?.id;
            if (currentUid == null || newUserUid == currentUid) continue;

            // Check if user has completed soulmate quiz
            final userData = await _userService.getCurrentUserData();
            if (userData == null) continue;

            final soulmateData = userData['soulmateData'];
            if (soulmateData == null || soulmateData is! Map) continue;
            if (soulmateData['completed'] != true) continue;

            // Check compatibility with new user
            try {
              final compatibility = await SoulmateService.getCompatibility(
                currentUid,
                newUserUid,
              );

              if (compatibility >= 90) {
                // New 90%+ compatible user joined - refresh soulmate count
                // DO NOT write to Firestore - count is derived, read-only
                // Reload game state to refresh count and check game readiness
                if (mounted) {
                  _loadGameState();
                }
              }
            } catch (_) {
              // Skip on error
            }
          }
        }
      });
    } catch (_) {
      // Fail-safe: silently ignore errors
    }
  }

  Future<void> _loadUserFlags() async {
    try {
      // DO NOT call updateSoulmateLinkedCount() - soulmate count is derived, read-only
      // Game state will be loaded by _loadGameState() which calculates count independently
    } catch (_) {
      // Fail-safe: keep defaults
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Soulmate'),
        centerTitle: true,
        backgroundColor: AppThemeKit.background,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppThemeKit.spacingMD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Verified Amity strip at top of this tab
              const VerifiedAmityBanner(),
              const SizedBox(height: AppThemeKit.spacingMD),
              
              // PART 1: MATCH SEGMENT
              _buildMatchSegment(context, theme),
              
              const SizedBox(height: AppThemeKit.spacingLG),
              
              // PART 2: TRACK SEGMENT
              _buildTrackSegment(context, theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMatchSegment(BuildContext context, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Matches',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _matchService.getMatchedUsersWithTimestamp(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Text(
                        'Error loading matches',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {},
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final matches = snapshot.data ?? [];

            if (matches.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant,
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 48,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'You have no matches – keep exploring.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: matches.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final match = matches[index];
                final matchedUid = match['userId'] as String?;
                
                if (matchedUid == null) {
                  return const SizedBox.shrink();
                }

                return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(matchedUid)
                      .get(),
                  builder: (context, userSnapshot) {
                    if (userSnapshot.connectionState == ConnectionState.waiting) {
                      return Container(
                        height: 80,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                      return const SizedBox.shrink();
                    }

                    final profile = _userService.documentToProfile(userSnapshot.data!);
                    if (profile == null) {
                      return const SizedBox.shrink();
                    }

                    final avatarUrl = profile.primaryPhotoUrl.trim();
                    return InkWell(
                      onTap: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.chatDetail,
                          arguments: ChatDetailArgs(profile: profile),
                        );
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                image: avatarUrl.isNotEmpty
                                    ? DecorationImage(
                                        image: NetworkImage(avatarUrl),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                                color: avatarUrl.isEmpty
                                    ? theme.colorScheme.surfaceContainerHighest
                                    : null,
                              ),
                              child: avatarUrl.isEmpty
                                  ? Icon(
                                      Icons.person_rounded,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.name,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${profile.branch} • ${profile.year}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildTrackSegment(BuildContext context, ThemeData theme) {
    if (_isLoadingGameState) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Track',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    // Display dynamic count
    final displayCount = _soulmateCount;
    
    // Check ALL conditions for purple CTA:
    // 1. X > 0 (soulmateCount > 0)
    // 2. gamePrepared == true
    // 3. Game not already played for current soulmate set
    final hasSoulmates = _soulmateCount > 0;
    final isGamePrepared = _gamePrepared;
    final isGameAvailable = hasSoulmates && isGamePrepared && !_gamePlayed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Track',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        
        // Soulmates count text (always show)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 90),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Soulmates available',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$displayCount ready now',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 16),
        
        // CTA VISIBILITY RULES (STRICT):
        // - If X == 0: show NO CTA (neither pink nor purple)
        // - If X > 0 AND prepareGameData() == true: show ONLY purple CTA
        // - If X > 0 AND prepareGameData() == false: show ONLY pink CTA
        if (hasSoulmates && isGameAvailable)
          // Purple CTA - only show when X > 0 AND game is prepared AND not played
          SoulmateGameCardInterest(
            isGameAvailable: true,
            onTap: _handleGameCardTap,
          )
        else if (hasSoulmates)
          // Pink CTA - show when X > 0 BUT game is NOT prepared
          SoulmateGameCardInterest(
            isGameAvailable: false,
            onTap: _handleGameCardTap,
          ),
        // If hasSoulmates == false, no CTA is shown (X == 0)
        
        const SizedBox(height: 16),
        
        // Trust microcopy
        Text(
          'This game returns whenever a new soulmate joins your universe.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

}
