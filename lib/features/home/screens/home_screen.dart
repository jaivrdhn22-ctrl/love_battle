import 'package:flutter/material.dart';
import '../../../core/constants/app_text.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.gender});

  final String gender;

  String get _formattedGender {
    if (gender.isEmpty) return 'Unknown';
    final lower = gender.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.home),
        centerTitle: true,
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
            const SizedBox(height: 24),
            if (gender.toLowerCase() == 'female')
              const Text(
                'Female-first experience (Phase-1)',
                textAlign: TextAlign.center,
              )
            else
              const Text(
                'Limited experience (Phase-1)',
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }
}

