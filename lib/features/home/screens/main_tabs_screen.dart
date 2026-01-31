import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/state/user_state.dart';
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
  }

  @override
  void dispose() {
    _controller.dispose();
    stopProfileStreamListener();
    super.dispose();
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
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(AppUI.r24),
              border: Border.all(color: theme.colorScheme.outlineVariant),
              boxShadow: AppUI.softShadow(Colors.black),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppUI.r24),
              child: NavigationBar(
                selectedIndex: _currentIndex,
                onDestinationSelected: (index) {
                  if (_currentIndex == index) return;
                  setState(() => _currentIndex = index);
                  _controller.animateToPage(
                    index,
                    duration: AppUI.med,
                    curve: AppUI.curve,
                  );
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Discover',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.auto_awesome_outlined),
                    selectedIcon: Icon(Icons.auto_awesome_rounded),
                    label: 'Soulmate',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.favorite_border_rounded),
                    selectedIcon: Icon(Icons.favorite_rounded),
                    label: 'Interest',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline_rounded),
                    selectedIcon: Icon(Icons.chat_bubble_rounded),
                    label: 'Chat',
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
