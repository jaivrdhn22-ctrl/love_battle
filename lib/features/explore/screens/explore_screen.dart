import 'package:flutter/material.dart';

import '../../home/screens/home_screen.dart';

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key, required this.gender});

  final String gender;

  @override
  Widget build(BuildContext context) {
    // Reuse the existing gender-based HomeScreen logic for Phase-1 Explore.
    return HomeScreen(gender: gender);
  }
}


