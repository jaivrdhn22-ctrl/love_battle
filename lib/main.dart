import 'package:flutter/material.dart';
import 'screens/welcome_screen.dart';

void main() {
  runApp(const LoveBattleApp());
}

class LoveBattleApp extends StatelessWidget {
  const LoveBattleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Love Battle',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.pink),
        useMaterial3: true,
      ),
      home: const WelcomeScreen(),
    );
  }
}
