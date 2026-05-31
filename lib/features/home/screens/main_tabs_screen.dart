import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/state/user_state.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/services/user_service.dart';
import '../../chats/screens/chats_screen.dart';
import '../../interests/screens/interests_screen.dart';
import '../../music/controllers/global_audio_controller.dart';
import '../../music/data/models/profile_music_model.dart' as music_model;
import '../../music/utils/profile_music_mapper.dart';
import '../../profile/models/profile_model.dart';
import '../../profile/screens/my_profile_screen.dart';
import 'home_screen.dart';

class MainTabsScreen extends StatefulWidget {
  const MainTabsScreen({super.key});

  

  @override
  State<MainTabsScreen> createState() => _MainTabsScreenState();
}

class _MainTabsScreenState extends State<MainTabsScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  late List<Widget> _tabs;
  late final PageController _controller;
  bool _hasScheduledAuthRedirect = false;
  DateTime? _lastBackPress;
  final GlobalKey<HomeScreenState> _homeKey = GlobalKey<HomeScreenState>();
  final GlobalAudioController _audio = GlobalAudioController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = PageController(initialPage: _currentIndex);
    _audio.setDiscoverTabActive(true);
    startProfileStreamListener();
    _refreshSoulmateCount();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _audio.setDiscoverTabActive(false);
    _controller.dispose();
    stopProfileStreamListener();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _audio.onAppLifecycleState(state);
  }

  void _onDiscoverProfileVisible(
    AmityProfile? profile,
    List<AmityProfile> profiles,
    int currentIndex,
  ) {
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] MainTabs._onDiscoverProfileVisible '
        'tabIndex=$_currentIndex profileId=${profile?.id} '
        'profileIndex=$currentIndex callbackReached=true',
      );
    }

    if (_currentIndex != 0) {
      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] MainTabs._onDiscoverProfileVisible BLOCKED '
          '(tabIndex=$_currentIndex != 0)',
        );
      }
      return;
    }

    if (profile == null) {
      if (kDebugMode) {
        debugPrint('[MusicTrace] MainTabs._onDiscoverProfileVisible profile=null → stop');
      }
      _audio.stop();
      return;
    }

    final music = profileMusicFromAmity(profile);
    if (kDebugMode) {
      debugPrint(
        '[MusicTrace] MainTabs profile.music=${profile.music} '
        'mappedMusic=$music trackId=${music?.trackId} '
        'startMs=${music?.startMs} durationMs=${music?.durationMs}',
      );
    }
    final allProfiles = profiles
        .map(profileMusicFromAmity)
        .whereType<music_model.ProfileMusic>()
        .toList();

    _audio.onProfileVisible(
      profile.id,
      music,
      allProfiles: allProfiles,
      currentIndex: currentIndex,
    );
  }

  void _activateDiscoverTab() {
    if (kDebugMode) {
      debugPrint('[MusicTrace] MainTabs._activateDiscoverTab');
    }
    _audio.setDiscoverTabActive(true);
    _homeKey.currentState?.reportCurrentProfileForPlayback();
  }

  void _deactivateDiscoverTab() {
    if (kDebugMode) {
      debugPrint('[MusicTrace] MainTabs._deactivateDiscoverTab');
    }
    _audio.setDiscoverTabActive(false);
  }

  Future<void> _refreshSoulmateCount() async {
    try {
      await UserService().updateSoulmateLinkedCount();
    } catch (_) {
      // Fail-safe: never crash UI
    }
  }

  void _handleNavTap(int index) {
    if (_currentIndex == index) return;

    if (_currentIndex == 0 && index != 0) {
      _deactivateDiscoverTab();
    } else if (_currentIndex != 0 && index == 0) {
      setState(() => _currentIndex = index);
      _controller.animateToPage(
        index,
        duration: AppUI.med,
        curve: AppUI.curve,
      );
      _activateDiscoverTab();
      return;
    }

    setState(() => _currentIndex = index);
    _controller.animateToPage(
      index,
      duration: AppUI.med,
      curve: AppUI.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // 🔒 HARD BLOCK: NO AUTH → NO HOME
    if (user == null) {
      return const SizedBox.shrink();
    }

    _hasScheduledAuthRedirect = false;

    _tabs = <Widget>[
      Container(
        color: Colors.transparent,
        child: HomeScreen(
          key: _homeKey,
          onDiscoverProfileVisible: _onDiscoverProfileVisible,
        ),
      ),
      Container(
        color: Colors.transparent,
        child: const InterestsScreen(),
      ),
      Container(
        color: Colors.transparent,
        child: const ChatsScreen(),
      ),
      Container(
        color: Colors.transparent,
        child: const MyProfileScreen(),
      ),
    ];

    return WillPopScope(
      onWillPop: () async {
        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
          _controller.animateToPage(
            0,
            duration: AppUI.med,
            curve: AppUI.curve,
          );
          _activateDiscoverTab();
          return false;
        }

        final now = DateTime.now();
        if (_lastBackPress == null ||
            now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
            ),
          );
          return false;
        }

        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: PageView(
          controller: _controller,
          physics: const NeverScrollableScrollPhysics(),
          children: _tabs,
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: context.colors.surface.withOpacity(0.75),
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: context.colors.surface.withOpacity(0.26),
                        blurRadius: 8,
                        spreadRadius: -4,
                        offset: const Offset(0, -2),
                      ),
                      BoxShadow(
                        color: context.colors.textPrimary.withOpacity(0.18),
                        blurRadius: 18,
                        spreadRadius: -2,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const totalTabs = 4;
                      final indicatorX =
                          -1.0 + (_currentIndex * (2.0 / (totalTabs - 1)));

                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedAlign(
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment(indicatorX, 0),
                            child: Container(
                              width: 58,
                              height: 36,
                              decoration: BoxDecoration(
                                color: context.colors.surface.withOpacity(0.25),
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            left: 10,
                            right: 10,
                            child: IgnorePointer(
                              child: Container(
                                height: 14,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      context.colors.surface.withOpacity(0.20),
                                      context.colors.surface.withOpacity(0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _PremiumNavItem(
                                customIcon: 'assets/icons/meu_icon.svg',
                                isSelected: _currentIndex == 0,
                                onTap: () => _handleNavTap(0),
                              ),
                              _PremiumNavItem(
                                icon: CupertinoIcons.heart,
                                isSelected: _currentIndex == 1,
                                onTap: () => _handleNavTap(1),
                              ),
                              _PremiumNavItem(
                                icon: CupertinoIcons.chat_bubble,
                                isSelected: _currentIndex == 2,
                                onTap: () => _handleNavTap(2),
                              ),
                              _PremiumNavItem(
                                icon: CupertinoIcons.person,
                                isSelected: _currentIndex == 3,
                                onTap: () => _handleNavTap(3),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Premium navigation item with glow effect and tap animation
class _PremiumNavItem extends StatefulWidget {
  const _PremiumNavItem({
    this.icon,
    this.customIcon,
    required this.isSelected,
    required this.onTap,
  });

  final IconData? icon;
  final String? customIcon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_PremiumNavItem> createState() => _PremiumNavItemState();
}

class _PremiumNavItemState extends State<_PremiumNavItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 220),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(
        parent: _scaleController,
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _handleTap() {
    _scaleController.forward().then((_) {
      _scaleController.reverse();
    });
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final pinkColor = context.colors.primary;
    final unselectedColor = context.colors.textSecondary;
    final targetOpacity = widget.isSelected ? 1.0 : 0.6;

    return Expanded(
      child: GestureDetector(
        onTap: _handleTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedBuilder(
          animation: _scaleAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: child,
            );
          },
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            opacity: targetOpacity,
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: widget.isSelected ? -1.5 : 0),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                builder: (context, value, child) {
                  return Transform.translate(
                    offset: Offset(0, value),
                    child: child,
                  );
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Soft ambient aura behind icon (only when selected)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: widget.isSelected
                              ? [
                                  pinkColor.withOpacity(0.14),
                                  pinkColor.withOpacity(0.0),
                                ]
                              : [
                                  Colors.transparent,
                                  Colors.transparent,
                                ],
                        ),
                        boxShadow: widget.isSelected
                            ? [
                                BoxShadow(
                                  color: pinkColor.withOpacity(0.18),
                                  blurRadius: 18,
                                  spreadRadius: -2,
                                ),
                              ]
                            : const [],
                      ),
                    ),
                    widget.customIcon != null
                        ? ColorFiltered(
                            colorFilter: ColorFilter.mode(
                              widget.isSelected ? pinkColor : unselectedColor,
                              BlendMode.srcIn,
                            ),
                            child: SvgPicture.asset(
                              widget.customIcon!,
                              width: 21,
                              height: 21,
                            ),
                          )
                        : Icon(
                            widget.icon,
                            size: 24,
                            color:
                                widget.isSelected ? pinkColor : unselectedColor,
                          ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}