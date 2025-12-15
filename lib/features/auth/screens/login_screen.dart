import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gender =
        ModalRoute.of(context)!.settings.arguments as String? ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Welcome to LoveBattle',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Gender: $gender',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 24),

            // 🔥 Female-first logic (Phase 1)
            if (gender == 'female')
              const Text(
                'You are seeing Female-first experience',
                style: TextStyle(color: Colors.pink),
              )
            else
              const Text(
                'Limited experience (Phase 1)',
                style: TextStyle(color: Colors.grey),
              ),
          ],
        ),
      ),
    );
  }
}
