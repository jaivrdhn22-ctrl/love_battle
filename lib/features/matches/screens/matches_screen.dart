import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart' show AppThemeKit;
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/widgets/banners.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../soulmate/widgets/soulmate_game_card_interest.dart';
import '../../soulmate/services/soulmate_service.dart';
import '../../soulmate/services/soulmate_guess_service.dart';
import '../../soulmate/services/soulmate_game_availability_service.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../profile/screens/full_profile_screen.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();
  final AuthService _authService = AuthService();
  final SoulmateGuessService _guessService = SoulmateGuessService();
  final SoulmateGameAvailabilityService _availabilityService = SoulmateGameAvailabilityService();
  
  int _soulmateCount = 0;
  bool _gamePrepared = false;
  bool _isLoadingGameState = true;
  bool _isLoading = true; // Overall loading state for smooth UI entry
  bool _isGameUnlocked = false; // Internal unlock state based on new soulmate detection
  DateTime? _lastPlayedAt; // Track when game was last played
  DateTime? _latestSoulmateCreatedAt; // Track latest soulmate creation time
  
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _usersListener;

  @override
  void initState() {
    super.initState();
    _loadUserFlags();
    _startNewUserListener();
    _loadGameState();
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
      
      // Load lastPlayedAt from game state
      DateTime? lastPlayedAt;
      try {
        final currentUid = _authService.currentUser?.uid;
        if (currentUid != null) {
          final gameStateDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUid)
              .collection('soulmateGame')
              .doc('state')
              .get();
          
          if (gameStateDoc.exists && gameStateDoc.data() != null) {
            final lastPlayedAtTimestamp = gameStateDoc.data()!['lastPlayedAt'];
            if (lastPlayedAtTimestamp is Timestamp) {
              lastPlayedAt = lastPlayedAtTimestamp.toDate();
            }
          }
        }
      } catch (_) {
        // Fail-safe: assume no lastPlayedAt
      }
      
      // Get latest soulmate creation time
      DateTime? latestSoulmateCreatedAt = await _getLatestSoulmateCreatedAt();
      
      // Determine unlock state:
      // - If no lastPlayedAt exists → unlock
      // - If latestSoulmateCreatedAt > lastPlayedAt → unlock (new soulmate arrived)
      // - Otherwise → lock
      bool isGameUnlocked = false;
      if (lastPlayedAt == null) {
        // No lastPlayedAt → allow open
        isGameUnlocked = true;
      } else if (latestSoulmateCreatedAt != null && latestSoulmateCreatedAt.isAfter(lastPlayedAt)) {
        // New soulmate appeared after last play → unlock
        isGameUnlocked = true;
      } else {
        // No new soulmate → keep locked
        isGameUnlocked = false;
      }
      
      if (mounted) {
        setState(() {
          _soulmateCount = soulmateCount;
          _gamePrepared = gamePrepared;
          _lastPlayedAt = lastPlayedAt;
          _latestSoulmateCreatedAt = latestSoulmateCreatedAt;
          _isGameUnlocked = isGameUnlocked;
          _isLoadingGameState = false;
          _isLoading = false; // Content ready, show UI
        });
      }
    } catch (e) {
      // On error, keep soulmate count but reset game state
      // Soulmate count should remain stable even if game prep fails
      if (mounted) {
        setState(() {
          // Don't reset soulmate count on error - it's independent
          _gamePrepared = false;
          _isGameUnlocked = false;
          _isLoadingGameState = false;
          _isLoading = false; // Even on error, show UI
        });
      }
    }
  }
  
  /// Get the latest creation time of users with >= 90% compatibility
  /// Returns null if no soulmates exist or on error
  Future<DateTime?> _getLatestSoulmateCreatedAt() async {
    try {
      final currentUid = _authService.currentUser?.uid;
      if (currentUid == null) return null;

      final userData = await _userService.getCurrentUserData();
      if (userData == null) return null;

      final currentGender = userData['gender']?.toString().toLowerCase() ?? '';
      if (currentGender.isEmpty) return null;

      // Determine opposite gender
      final oppositeGender = currentGender == 'female' ? 'male' : 'female';

      // Query Firestore for verified users of opposite gender
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('gender', isEqualTo: oppositeGender)
          .where('amityVerified', isEqualTo: true)
          .limit(200)
          .get();

      DateTime? latestCreatedAt;
      
      // Check compatibility for each user and track latest createdAt
      for (var doc in querySnapshot.docs) {
        if (doc.id == currentUid) continue;
        
        try {
          final compatibility = await SoulmateService.getCompatibility(currentUid, doc.id);
          if (compatibility >= 90) {
            // This is a soulmate - check createdAt
            final data = doc.data();
            final createdAtTimestamp = data['createdAt'];
            DateTime? createdAt;
            
            if (createdAtTimestamp is Timestamp) {
              createdAt = createdAtTimestamp.toDate();
            } else if (createdAtTimestamp is DateTime) {
              createdAt = createdAtTimestamp;
            }
            
            if (createdAt != null) {
              if (latestCreatedAt == null || createdAt.isAfter(latestCreatedAt)) {
                latestCreatedAt = createdAt;
              }
            }
          }
        } catch (_) {
          // Skip on error
        }
      }
      
      return latestCreatedAt;
    } catch (e) {
      // Fail-safe: return null on error
      return null;
    }
  }

  void _handleGameCardTap() {
    final hasSoulmates = _soulmateCount > 0;
    final isGamePrepared = _gamePrepared;
    final isGameUnlocked = _isGameUnlocked;
    
    // Determine if game can be opened:
    // - Must have soulmates
    // - Game must be prepared
    // - Game must be unlocked (new soulmate appeared or never played)
    final canOpenGame = hasSoulmates && isGamePrepared && isGameUnlocked;
    
    if (canOpenGame) {
      // Game is unlocked and ready - open it
      Navigator.pushNamed(context, AppRoutes.soulmateGuessGame);
    } else if (hasSoulmates && !isGameUnlocked) {
      // Game is locked - show premium modal dialog
      showDialog(
        context: context,
        barrierColor: Colors.black.withOpacity(0.4),
        builder: (context) => _SoulmateLockedDialog(),
      );
    } else if (hasSoulmates && !isGamePrepared) {
      // Game not ready - show message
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
  /// When a new user with >= 90% compatibility joins, refresh soulmate count and unlock game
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
                // New 90%+ compatible user joined - this is a new soulmate!
                // Get the new user's createdAt timestamp
                final newUserData = newUserDoc.data();
                DateTime? newUserCreatedAt;
                if (newUserData != null) {
                  final createdAtTimestamp = newUserData['createdAt'];
                  if (createdAtTimestamp is Timestamp) {
                    newUserCreatedAt = createdAtTimestamp.toDate();
                  } else if (createdAtTimestamp is DateTime) {
                    newUserCreatedAt = createdAtTimestamp;
                  }
                }
                
                if (mounted) {
                  // Refresh soulmate count
                  final soulmateCount = await _availabilityService.getSoulmateCount();
                  
                  // Update latest soulmate creation time
                  DateTime? latestCreatedAt = newUserCreatedAt;
                  if (_latestSoulmateCreatedAt != null && 
                      newUserCreatedAt != null &&
                      _latestSoulmateCreatedAt!.isAfter(newUserCreatedAt)) {
                    latestCreatedAt = _latestSoulmateCreatedAt;
                  }
                  
                  // Check if game should unlock
                  bool isGameUnlocked = false;
                  if (_lastPlayedAt == null) {
                    // No lastPlayedAt → unlock
                    isGameUnlocked = true;
                  } else if (latestCreatedAt != null && latestCreatedAt.isAfter(_lastPlayedAt!)) {
                    // New soulmate appeared after last play → unlock
                    isGameUnlocked = true;
                  }
                  
                  setState(() {
                    _soulmateCount = soulmateCount;
                    if (latestCreatedAt != null) {
                      _latestSoulmateCreatedAt = latestCreatedAt;
                    }
                    _isGameUnlocked = isGameUnlocked;
                  });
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

  Widget _buildPremiumLoading({Key? key}) {
    return Container(
      key: key,
      color: const Color(0xFFFDF6F8),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // glowing pulse heart
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.9, end: 1.08),
              duration: const Duration(milliseconds: 1600),
              curve: Curves.easeInOut,
              builder: (context, value, child) {
                return Transform.scale(
                  scale: value,
                  child: child,
                );
              },
              onEnd: () {
                if (mounted) setState(() {});
              },
              child: Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color(0xFFFF4D8D).withOpacity(0.25),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: Color(0xFFFF4D8D),
                  size: 44,
                ),
              ),
            ),

            const SizedBox(height: 26),

            Text(
              "Preparing something beautiful…",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black.withOpacity(0.65),
              ),
            ),

            const SizedBox(height: 8),

            Text(
              "Your universe is aligning ✨",
              style: TextStyle(
                fontSize: 13,
                color: Colors.black.withOpacity(0.35),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent({Key? key}) {
    final theme = Theme.of(context);
    return Stack(
      key: key,
      children: [
        // Global romantic cinematic gradient background
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFFFF9F9), // Luxury white
                  const Color(0xFFFDEFF3), // Very soft pink
                ],
              ),
            ),
            child: Stack(
              children: [
                // Floating light blobs for depth
                Positioned(
                  top: -50,
                  right: -50,
                  width: 200,
                  height: 200,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppThemeKit.rosePink.withOpacity(0.15),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -80,
                  left: -80,
                  width: 250,
                  height: 250,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppThemeKit.lavender.withOpacity(0.12),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(AppThemeKit.spacingMD),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                // Verified Amity strip at top of this tab
                Opacity(
                  opacity: 0.85,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: const VerifiedAmityBanner(),
                  ),
                ),
                const SizedBox(height: 28),
            
                // PART 1: MATCH SEGMENT
                _buildMatchSegment(context, theme),
                
                const SizedBox(height: 28),
                
                // PART 2: TRACK SEGMENT
                _buildTrackSegment(context, theme),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: _isLoading
          ? _buildPremiumLoading(key: const ValueKey('loading'))
          : _buildMainContent(key: const ValueKey('content')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Container(
        color: const Color(0xFFFDF6F8), // base app bg (important)
        child: Scaffold(
          backgroundColor: const Color(0xFFFDF6F8),
          appBar: AppBar(
            title: const Text(
              'Soulmate',
              style: TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
          ),
          extendBodyBehindAppBar: true,
          body: _buildBody(),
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
        const SizedBox(height: 24),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _matchService.getMatchedUsersWithTimestamp(),
          builder: (context, snapshot) {
            // Premium loading: single centered loader, hide UI
            if (snapshot.connectionState == ConnectionState.waiting && 
                snapshot.data == null) {
              return const Center(
                child: AmorLoader(fullScreen: true),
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
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppThemeKit.rosePink.withOpacity(0.15),
                            AppThemeKit.rosePink.withOpacity(0.08),
                          ],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.star_rounded,
                        size: 36,
                        color: AppThemeKit.rosePink,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'You have no matches yet',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppThemeKit.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your story is just beginning ✨',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.5,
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
              separatorBuilder: (context, index) => const SizedBox(height: 18),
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
                    // Premium UX: no inline loaders - show placeholder or skip
                    if (userSnapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox.shrink();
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
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.profile,
                                  arguments: FullProfileArgs(profile: profile),
                                );
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 78,
                                height: 78,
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
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.08),
                                      blurRadius: 12,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: avatarUrl.isEmpty
                                    ? Icon(
                                        Icons.person_rounded,
                                        color: theme.colorScheme.onSurfaceVariant,
                                      )
                                    : null,
                              ),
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${profile.branch} • ${profile.year}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary.withOpacity(0.75),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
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
          // Premium header with sparkle icon circle
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.25),
                      AppThemeKit.lavender.withOpacity(0.20),
                    ],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppThemeKit.rosePink.withOpacity(0.15),
                      blurRadius: 12,
                      spreadRadius: 0,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: AppThemeKit.rosePink,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Soulmate',
                      style: AppThemeKit.headlineMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppThemeKit.textPrimary,
                        fontSize: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 54),
            child: Text(
              'Your universe is aligning someone special',
              style: AppThemeKit.bodyMedium.copyWith(
                color: AppThemeKit.textSecondary,
                fontWeight: FontWeight.w400,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Center(child: AmorLoader(fullScreen: true)),
        ],
      );
    }

    // Display dynamic count
    final displayCount = _soulmateCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Premium header with sparkle icon circle
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppThemeKit.rosePink.withOpacity(0.25),
                    AppThemeKit.lavender.withOpacity(0.20),
                  ],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppThemeKit.rosePink.withOpacity(0.15),
                    blurRadius: 12,
                    spreadRadius: 0,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: AppThemeKit.rosePink,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Soulmate',
                    style: AppThemeKit.headlineMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppThemeKit.textPrimary,
                      fontSize: 28,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(left: 54),
          child: Text(
            'Your universe is aligning someone special',
            style: AppThemeKit.bodyMedium.copyWith(
              color: AppThemeKit.textSecondary,
              fontWeight: FontWeight.w400,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 28),
        
        // Soulmates count premium info pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: AppThemeKit.rosePink.withOpacity(0.15),
            borderRadius: BorderRadius.circular(30),
          ),
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w400,
                color: AppThemeKit.textPrimary,
              ),
              children: [
                const TextSpan(text: 'Soulmates available for you: '),
                TextSpan(
                  text: '$displayCount',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppThemeKit.rosePink,
                  ),
                ),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 24),
        
        // Real-time check for game unlock state using StreamBuilder
        // Always show premium card, but control unlock/lock internally
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _getGameStateStream(),
          builder: (context, snapshot) {
            // Update lastPlayedAt from stream
            DateTime? lastPlayedAt;
            if (snapshot.hasData && snapshot.data!.exists && snapshot.data!.data() != null) {
              final lastPlayedAtTimestamp = snapshot.data!.data()!['lastPlayedAt'];
              if (lastPlayedAtTimestamp is Timestamp) {
                lastPlayedAt = lastPlayedAtTimestamp.toDate();
              }
            }
            
            // Recalculate unlock state when lastPlayedAt changes
            bool isGameUnlocked = false;
            if (lastPlayedAt == null) {
              // No lastPlayedAt → allow open
              isGameUnlocked = true;
            } else if (_latestSoulmateCreatedAt != null && 
                      _latestSoulmateCreatedAt!.isAfter(lastPlayedAt)) {
              // New soulmate appeared after last play → unlock
              isGameUnlocked = true;
            } else {
              // No new soulmate → keep locked
              isGameUnlocked = false;
            }
            
            // Update state if lastPlayedAt changed
            if (_lastPlayedAt != lastPlayedAt) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {
                    _lastPlayedAt = lastPlayedAt;
                    _isGameUnlocked = isGameUnlocked;
                  });
                }
              });
            }
            
            // Always show premium Soulmate Feature card
            // Control unlock/lock internally
            final hasSoulmates = _soulmateCount > 0;
            final isGamePrepared = _gamePrepared;
            final canOpenGame = hasSoulmates && isGamePrepared && isGameUnlocked;
            
            if (hasSoulmates) {
              // Show premium card with appropriate state
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 200),
                builder: (context, value, child) {
                  return Opacity(
                    opacity: canOpenGame ? value : 0.9 * value,
                    child: child,
                  );
                },
                child: SoulmateGameCardInterest(
                  isGameAvailable: canOpenGame,
                  onTap: _handleGameCardTap,
                ),
              );
            } else {
              // Locked premium card when no soulmates available
              return _buildLockedSoulmateCard(theme);
            }
          },
        ),
        
        const SizedBox(height: 28),
        
        // Trust microcopy
        Text(
          'This game returns whenever a new soulmate joins your universe.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary.withOpacity(0.72),
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 140),
      ],
    );
  }

  /// Get real-time stream for game state document
  /// Returns stream that listens to users/{uid}/soulmateGame/state
  Stream<DocumentSnapshot<Map<String, dynamic>>> _getGameStateStream() {
    final currentUid = _authService.currentUser?.uid;
    if (currentUid == null) {
      // Return empty stream if no user
      return Stream<DocumentSnapshot<Map<String, dynamic>>>.empty();
    }
    
    try {
      return FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .collection('soulmateGame')
          .doc('state')
          .snapshots();
    } catch (e) {
      // Fail-safe: return empty stream on error
      return Stream<DocumentSnapshot<Map<String, dynamic>>>.empty();
    }
  }

  Widget _buildLockedSoulmateCard(ThemeData theme) {
    return Opacity(
      opacity: 0.92,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppThemeKit.rosePink.withOpacity(0.15),
                        AppThemeKit.rosePink.withOpacity(0.08),
                      ],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.favorite_rounded,
                    size: 28,
                    color: AppThemeKit.rosePink.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Soulmate Feature',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppThemeKit.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'This unlocks when a compatible soul appears',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }


}

/// Premium centered modal dialog shown when soulmate game is locked
class _SoulmateLockedDialog extends StatelessWidget {
  const _SoulmateLockedDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 30,
              offset: const Offset(0, 10),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Premium sparkle icon with gradient background
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.25),
                      AppThemeKit.lavender.withOpacity(0.20),
                    ],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppThemeKit.rosePink.withOpacity(0.2),
                      blurRadius: 16,
                      spreadRadius: 0,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: AppThemeKit.rosePink,
                  size: 32,
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Title
              Text(
                'Your Destiny is Aligning ✨',
                style: AppThemeKit.headlineMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppThemeKit.textPrimary,
                  fontSize: 24,
                ),
                textAlign: TextAlign.center,
              ),
              
              const SizedBox(height: 20),
              
              // Message
              Text(
                'The soulmate journey unfolds in rare moments.\n\n'
                'A new chapter will unlock when a new soulmate enters your universe.\n\n'
                'Until then, keep exploring and discovering — someone special is on the way.',
                style: AppThemeKit.bodyMedium.copyWith(
                  color: AppThemeKit.textSecondary,
                  height: 1.6,
                  fontSize: 15,
                ),
                textAlign: TextAlign.center,
              ),
              
              const SizedBox(height: 32),
              
              // Premium button
              SizedBox(
                width: double.infinity,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppThemeKit.rosePink,
                            AppThemeKit.lavender,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppThemeKit.rosePink.withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        "OK, I'll keep exploring",
                        style: AppThemeKit.bodyLarge.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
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
