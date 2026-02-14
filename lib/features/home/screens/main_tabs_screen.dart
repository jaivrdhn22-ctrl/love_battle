import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/state/user_state.dart';
import '../../../shared/services/algorithm_score_service.dart';
import '../../../shared/services/user_service.dart';
import '../../chats/screens/chats_screen.dart';
import '../../interests/screens/interests_screen.dart';
import '../../matches/screens/matches_screen.dart';
import 'home_screen.dart';

class MainTabsScreen extends StatefulWidget {
  const MainTabsScreen({super.key, required this.gender});

  final String gender;

  @override
  State<MainTabsScreen> createState() => _MainTabsScreenState();
}

class _MainTabsScreenState extends State<MainTabsScreen> {
  int _currentIndex = 0;
  late List<Widget> _tabs;
  late final PageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PageController(initialPage: _currentIndex);
    startProfileStreamListener();
    _refreshSoulmateCount();
  }

  @override
  void dispose() {
    _controller.dispose();
    stopProfileStreamListener();
    super.dispose();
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.welcome,
          (_) => false,
        );
      });

      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    _tabs = <Widget>[
      Container(
        color: theme.colorScheme.background,
        child: HomeScreen(gender: widget.gender),
      ),
      Container(
        color: theme.colorScheme.background,
        child: const MatchesScreen(),
      ),
      Container(
        color: theme.colorScheme.background,
        child: const InterestsScreen(),
      ),
      Container(
        color: theme.colorScheme.background,
        child: const ChatsScreen(),
      ),
    ];

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: PageView(
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        children: _tabs,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(
                height: 78,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.20),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.10),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _PremiumNavItem(
                      icon: Icons.auto_awesome_rounded,
                      label: 'Discover',
                      isSelected: _currentIndex == 0,
                      onTap: () => _handleNavTap(0),
                    ),
                    _PremiumNavItem(
                      icon: Icons.favorite_rounded,
                      label: 'Soulmate',
                      isSelected: _currentIndex == 1,
                      onTap: () => _handleNavTap(1),
                    ),
                    _PremiumNavItem(
                      icon: Icons.favorite_border_rounded,
                      label: 'Interest',
                      isSelected: _currentIndex == 2,
                      onTap: () => _handleNavTap(2),
                    ),
                    _PremiumNavItem(
                      icon: Icons.chat_bubble_rounded,
                      label: 'Chat',
                      isSelected: _currentIndex == 3,
                      onTap: () => _handleNavTap(3),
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

/// Premium navigation item with glow effect and tap animation
class _PremiumNavItem extends StatefulWidget {
  const _PremiumNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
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
    final pinkColor = const Color(0xFFE88FA3);
    final unselectedColor = const Color(0xFF9B8F8F);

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
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  // Glow effect behind icon (only when selected)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: widget.isSelected
                            ? [
                                pinkColor.withOpacity(0.20),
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
                                color: pinkColor.withOpacity(0.30),
                                blurRadius: 12,
                                spreadRadius: 3,
                              ),
                            ]
                          : [],
                    ),
                  ),
                  // Icon
                  Icon(
                    widget.icon,
                    size: 24,
                    color: widget.isSelected ? pinkColor : unselectedColor,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // Label
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 0.3,
                  fontWeight: widget.isSelected
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: widget.isSelected ? pinkColor : unselectedColor,
                ),
                child: Text(widget.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
