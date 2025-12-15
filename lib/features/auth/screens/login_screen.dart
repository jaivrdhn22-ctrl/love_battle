import 'package:flutter/material.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_text.dart';
import '../../../shared/widgets/app_button.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  String _formatGender(String gender) {
    if (gender.isEmpty) return '';
    return gender[0].toUpperCase() + gender.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final selectedGender =
        (ModalRoute.of(context)?.settings.arguments as String?) ?? 'female';
    debugPrint('Selected gender on login: $selectedGender');

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppText.appName),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 32),
            Text(
              AppText.login,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Continuing as ${_formatGender(selectedGender)}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
            ),
            const SizedBox(height: 40),
            AppButton(
              label: 'Continue',
              onPressed: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.home,
                  arguments: selectedGender,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

