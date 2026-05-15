import 'package:flutter/material.dart';

import '../services/boost_service.dart';
import '../services/boost_session_storage.dart';
import 'boost_completion_modal.dart';

/// Presents the boost completion summary once per completed session when
/// `boostCompletionPending` is true (including after cold start).
class BoostCompletionCoordinator extends StatefulWidget {
  const BoostCompletionCoordinator({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<BoostCompletionCoordinator> createState() =>
      _BoostCompletionCoordinatorState();
}

class _BoostCompletionCoordinatorState extends State<BoostCompletionCoordinator>
    with WidgetsBindingObserver {
  bool _modalOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BoostSessionStorage.instance.completionPending
        .addListener(_onCompletionPendingChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await BoostSessionStorage.instance.hydrateFromDisk();
      await BoostService.instance.syncBoostState();
      await _presentIfNeeded();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BoostSessionStorage.instance.completionPending
        .removeListener(_onCompletionPendingChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future<void>(() async {
        await BoostService.instance.syncBoostState();
        await _presentIfNeeded();
      });
    }
  }

  void _onCompletionPendingChanged() {
    if (BoostSessionStorage.instance.completionPending.value) {
      _presentIfNeeded();
    }
  }

  Future<void> _presentIfNeeded() async {
    if (!mounted || _modalOpen) return;
    await BoostSessionStorage.instance.hydrateFromDisk();
    final pending = await BoostSessionStorage.instance.isCompletionPending();
    if (!pending || !mounted) return;

    final session =
        await BoostSessionStorage.instance.loadLastCompletedSession();
    if (!mounted) return;
    if (session == null) {
      await BoostSessionStorage.instance.clearCompletionPending();
      return;
    }

    final nav = widget.navigatorKey.currentState;
    final navCtx = nav?.context;
    if (navCtx == null || !navCtx.mounted) return;

    _modalOpen = true;
    try {
      await showBoostCompletionModal(navCtx, session);
    } finally {
      _modalOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
