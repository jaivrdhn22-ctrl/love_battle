import 'package:flutter/material.dart';
import '../../../core/constants/app_text.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.userType});

  final String userType;

  String get _formattedGender {
    if (userType.isEmpty) return 'Unknown';
    final lower = userType.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.home),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Welcome to LoveBattle',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              'Gender: $_formattedGender',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

