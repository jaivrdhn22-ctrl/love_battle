import 'package:flutter/material.dart';

import 'app_colors.dart';

extension ThemeContextExtensions on BuildContext {
  AppColors get colors =>
      Theme.of(this).brightness == Brightness.dark ? darkColors : lightColors;
}
