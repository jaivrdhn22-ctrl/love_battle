
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/theme/theme.dart' show AppThemeKit;
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/match_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/amor_loader.dart';
import '../../chats/screens/chat_detail_screen.dart';
import '../../profile/screens/full_profile_screen.dart';
import '../../connections/presentation/widgets/liked_you_section.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final MatchService _matchService = MatchService();
  final UserService _userService = UserService();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Container(
        color: context.colors.background,
        child: Scaffold(
          backgroundColor: context.colors.background,
          appBar: null,
          extendBodyBehindAppBar: false,
          body: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.colors.background,
                        Theme.of(context).brightness == Brightness.dark
                            ? context.colors.background.withOpacity(0.96)
                            : const Color(0xFFFDEFF3),
                      ],
                    ),
                  ),
                  child: Stack(
                    children: [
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
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(AppThemeKit.spacingMD),
                  children: [
                    const SizedBox(height: 8),
                    const LikedYouSection(),
                    const SizedBox(height: 24),
                    StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _matchService.getMatchedUsersWithTimestamp(),
                      builder: (context, snapshot) {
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
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: Theme.of(context).colorScheme.error,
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
                              color: context.colors.surface,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: context.colors.textPrimary.withOpacity(0.06),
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
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: context.colors.textPrimary,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Your story is just beginning ✨',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        color: context.colors.textSecondary,
                                        height: 1.5,
                                      ),
                                ),
                              ],
                            ),
                          );
                        }

                        return Column(
                          children: [
                            ...List.generate(matches.length, (index) {
                              final match = matches[index];
                              final matchedUid = match['userId'] as String?;

                              if (matchedUid == null) return const SizedBox.shrink();

                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: index < matches.length - 1 ? 18 : 0,
                                ),
                                child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                                  future: FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(matchedUid)
                                      .get(),
                                  builder: (context, userSnapshot) {
                                    if (userSnapshot.connectionState == ConnectionState.waiting) {
                                      return const SizedBox.shrink();
                                    }

                                    if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                                      return const SizedBox.shrink();
                                    }

                                    final profile = _userService.documentToProfile(userSnapshot.data!);
                                    if (profile == null) return const SizedBox.shrink();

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
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 18, vertical: 20),
                                        decoration: BoxDecoration(
                                          color: context.colors.surface,
                                          borderRadius: BorderRadius.circular(22),
                                          boxShadow: [
                                            BoxShadow(
                                              color: context.colors.textPrimary.withOpacity(0.06),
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
                                                      ? Theme.of(context)
                                                          .colorScheme
                                                          .surfaceContainerHighest
                                                      : null,
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: context.colors.textPrimary.withOpacity(0.08),
                                                      blurRadius: 12,
                                                      offset: const Offset(0, 3),
                                                    ),
                                                  ],
                                                ),
                                                child: avatarUrl.isEmpty
                                                    ? Icon(
                                                        Icons.person_rounded,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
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
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleMedium
                                                        ?.copyWith(
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    '${profile.branch} • ${profile.year}',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: context.colors.textSecondary
                                                              .withOpacity(0.75),
                                                        ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant
                                                  .withOpacity(0.5),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            }),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
