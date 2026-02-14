import 'package:flutter/material.dart';

mixin SafeStateResetMixin<T extends StatefulWidget> on State<T> {

  bool get isLoadingActive;

  void resetLoadingState();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (isLoadingActive) {
      Future.microtask(() {
        if (mounted) {
          resetLoadingState();
        }
      });
    }
  }
}

