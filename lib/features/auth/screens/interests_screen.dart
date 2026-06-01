import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/data/dummy_data.dart';
import '../../../core/ui/global_background.dart';
import '../../../core/utils/safe_state_reset_mixin.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/user_service.dart';
import '../../../shared/widgets/buttons.dart';

// ─── Design tokens ────────────────────────────────────────────────────────────
class _C {
  // Backgrounds
  static const chipBg         = Color(0x0FFFFFFF); // ~6% white
  static const chipBorder     = Color(0x18FFFFFF); // ~9% white
  static const chipSelBg      = Color(0x288963F5); // 16% accent
  static const chipSelBorder  = Color(0x608963F5); // 38% accent
  static const chipSelGlow    = Color(0x1A6B3FD8);

  // Text
  static const textH          = Color(0xFFF2EEFF); // heading
  static const textSub        = Color(0xFF9A90BE); // subtitle / labels
  static const textChip       = Color(0xFFBFB8DC); // unselected chip
  static const textChipSel    = Color(0xFFD6C8FF); // selected chip
  static const textMuted      = Color(0xFF5E5580); // very muted

  // Accent
  static const accent         = Color(0xFF8963F5);
  static const accentMid      = Color(0xFFA56BF7);
  static const accentEnd      = Color(0xFFBF72FF);
  static const accentGlow     = Color(0xFF5530BB);

  // Tray
  static const trayBg         = Color(0x0CFFFFFF);
  static const trayBorder     = Color(0x14FFFFFF);
  static const trayPillBg     = Color(0x308963F5);
  static const trayPillBorder = Color(0x508963F5);
  static const trayPillText   = Color(0xFFBBA6FF);

  // Section label
  static const sectionLbl     = Color(0xFF4E4870);

  // Check circle
  static const checkCircle    = Color(0xCC8963F5);
}

// ─── Interest model ───────────────────────────────────────────────────────────
class _Item {
  final String   label;
  final IconData icon;
  const _Item(this.label, this.icon);
}

const _kPopular = <_Item>[
  _Item('Coffee',      Icons.coffee_outlined),
  _Item('Coding',      Icons.code_rounded),
  _Item('Gym',         Icons.fitness_center_outlined),
  _Item('Music',       Icons.music_note_outlined),
  _Item('Dance',       Icons.self_improvement_outlined),
  _Item('Photography', Icons.camera_alt_outlined),
  _Item('Movies',      Icons.movie_filter_outlined),
  _Item('K-dramas',    Icons.tv_outlined),
];

const _kMore = <_Item>[
  _Item('Sports',       Icons.sports_outlined),
  _Item('Basketball',   Icons.sports_basketball_outlined),
  _Item('Cricket',      Icons.sports_cricket_outlined),
  _Item('Travel',       Icons.flight_takeoff_outlined),
  _Item('Reading',      Icons.menu_book_outlined),
  _Item('Startups',     Icons.rocket_launch_outlined),
  _Item('Fashion',      Icons.checkroom_outlined),
  _Item('Food',         Icons.restaurant_outlined),
  _Item('Campus fests', Icons.celebration_outlined),
  _Item('Night walks',  Icons.nightlight_outlined),
  _Item('Robotics',     Icons.smart_toy_outlined),
  _Item('Guitar',       Icons.music_note_outlined),
];

// ─────────────────────────────────────────────────────────────────────────────

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen>
    with TickerProviderStateMixin, SafeStateResetMixin {

  final AuthService _auth  = AuthService();
  final UserService _users = UserService();

  final Set<String> _sel = {};
  bool _loading = false;

  @override bool get isLoadingActive => _loading;
  @override void resetLoadingState() => setState(() => _loading = false);

  // Entrance
  late AnimationController _entCtrl;
  late Animation<double>   _fadeA;
  late Animation<Offset>   _slideA;

  // Per-chip scale
  final Map<String, AnimationController> _chipCtrl = {};

  // CTA pulse
  late AnimationController _ctaCtrl;
  late Animation<double>   _ctaA;

  // Tray slide-up
  late AnimationController _trayCtrl;
  late Animation<Offset>   _trayA;
  bool _trayShown = false;

  @override
  void initState() {
    super.initState();

    _entCtrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 500));
    _fadeA  = CurvedAnimation(parent: _entCtrl, curve: AppUI.curve)
        .drive(Tween(begin: 0.0, end: 1.0));
    _slideA = CurvedAnimation(parent: _entCtrl, curve: AppUI.curve)
        .drive(Tween(begin: const Offset(0, 0.05), end: Offset.zero));
    _entCtrl.forward();

    _ctaCtrl = AnimationController(vsync: this, duration: AppUI.med);
    _ctaA    = CurvedAnimation(parent: _ctaCtrl, curve: AppUI.curve)
        .drive(Tween(begin: 1.0, end: 1.03));

    _trayCtrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 360));
    _trayA    = CurvedAnimation(parent: _trayCtrl,
        curve: Curves.easeOutCubic)
        .drive(Tween(begin: const Offset(0, 1), end: Offset.zero));

    _loadExisting();
    unawaited(_users.persistOnboardingStep(OnboardingSteps.interests));
  }

  Future<void> _loadExisting() async {
    try {
      final data = await _users.getCurrentUserData();
      if (data != null && data['interests'] != null) {
        final list = (data['interests'] as List)
            .map((e) => _tc(e.toString()))
            .toList();
        if (!mounted) return;
        setState(() {
          _sel.addAll(list);
          for (final i in list) _ensureChipCtrl(i);
          if (_sel.isNotEmpty && !_trayShown) {
            _trayShown = true;
            _trayCtrl.forward();
          }
        });
      }
    } catch (_) {}
  }

  void _ensureChipCtrl(String s) {
    if (!_chipCtrl.containsKey(s)) {
      _chipCtrl[s] = AnimationController(vsync: this, duration: AppUI.fast)
        ..value = 1.0;
    }
  }

  @override
  void dispose() {
    _entCtrl.dispose();
    _ctaCtrl.dispose();
    _trayCtrl.dispose();
    for (final c in _chipCtrl.values) c.dispose();
    super.dispose();
  }

  String _tc(String t) => t.split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
      .join(' ');

  void _toggle(String raw) {
    final s = _tc(raw.trim());
    final was = _sel.contains(s);
    final prevOk = _canGo;

    setState(() {
      if (was) {
        _sel.remove(s);
        _chipCtrl[s]?.reverse();
      } else {
        _sel.add(s);
        _ensureChipCtrl(s);
        _chipCtrl[s]?.forward(from: 0.0);
        if (!_trayShown) {
          _trayShown = true;
          _trayCtrl.forward();
        }
      }
    });

    if (!prevOk && _canGo) {
      _ctaCtrl.forward(from: 0.0).then((_) => _ctaCtrl.reverse());
    }
  }

  bool get _canGo => _sel.length >= 3;

  Future<void> _save() async {
    if (!_canGo) return;
    setState(() => _loading = true);
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('No user');
      final data = await _users.getCurrentUserData();
      if (data == null) throw Exception('No user data');

      final doc = _users.currentUserDoc;
      if (doc != null) {
        await doc.set({
          'interests'          : _sel.toList(),
          'interestsCompleted' : true,
          'onboardingStep'     : OnboardingSteps.questions,
          'updatedAt'          : FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      if (mounted) {
        AppNavigator.pushReplacementNamed(context, AppRoutes.soulmateQuestions);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to save: $e'),
          behavior: SnackBarBehavior.floating,
        ));
        setState(() => _loading = false);
      }
    }
  }

  // ─── Add-custom bottom sheet ──────────────────────────────────────────────
  Future<void> _addCustomSheet() async {
    final ctrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xF00D0F1E),
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(
                top: BorderSide(color: Color(0x1AFFFFFF), width: 0.5),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              24, 24, 24,
              MediaQuery.of(ctx).viewInsets.bottom + 28,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 38, height: 3.5,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: const Color(0x44FFFFFF),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Text('Add your interest',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700,
                    color: _C.textH, letterSpacing: -0.4, height: 1.2)),
                const SizedBox(height: 6),
                const Text('Something unique to you',
                  style: TextStyle(fontSize: 14, color: _C.textSub,
                    fontWeight: FontWeight.w400)),
                const SizedBox(height: 22),
                // Field
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0x0CFFFFFF),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x18FFFFFF)),
                  ),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 24,
                    style: const TextStyle(color: _C.textH, fontSize: 16,
                      fontWeight: FontWeight.w500),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Street photography',
                      hintStyle: TextStyle(color: _C.textMuted, fontSize: 16),
                      counterText: '',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 18, vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Button
                _GradientButton(
                  label: 'Add interest',
                  onTap: () {
                    final v = ctrl.text.trim();
                    if (v.isNotEmpty) {
                      if (ctx.mounted) AppNavigator.pop(ctx);
                      final n = _tc(v);
                      if (!_sel.contains(n)) _toggle(n);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── BUILD ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final bp = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
      ),
      body: GlobalBackground(
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              // ── Scrollable content ───────────────────────────────────────
              FadeTransition(
                opacity: _fadeA,
                child: SlideTransition(
                  position: _slideA,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(24, 8, 24, bp + 220),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(),
                        const SizedBox(height: 32),
                        _sectionLabel('Popular picks'),
                        const SizedBox(height: 14),
                        _chipWrap(_kPopular),
                        const SizedBox(height: 28),
                        _sectionLabel('More options'),
                        const SizedBox(height: 14),
                        _chipWrap(_kMore, withAddOwn: true),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Bottom panel ─────────────────────────────────────────────
              Positioned(
                left: 0, right: 0, bottom: 0,
                child: _bottomPanel(bp),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Header ───────────────────────────────────────────────────────────────
  Widget _header() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('What are\nyou into?',
        style: TextStyle(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          color: _C.textH,
          height: 1.10,
          letterSpacing: -0.8,
        ),
      ),
      const SizedBox(height: 10),
      const Text('Choose at least 3 things you genuinely enjoy',
        style: TextStyle(
          fontSize: 15.5,
          color: _C.textSub,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
      ),
    ],
  );

  // ─── Section label ────────────────────────────────────────────────────────
  Widget _sectionLabel(String t) => Text(
    t.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: _C.sectionLbl,
      letterSpacing: 1.6,
    ),
  );

  // ─── Chip wrap ────────────────────────────────────────────────────────────
  Widget _chipWrap(List<_Item> items, {bool withAddOwn = false}) {
    final customs = withAddOwn
        ? _sel.where((s) =>
            !_kPopular.any((p) => p.label == s) &&
            !_kMore.any((m) => m.label == s)).toList()
        : <String>[];

    return Wrap(
      spacing: 10,
      runSpacing: 12,
      children: [
        for (final item in items)
          _chip(item.label, item.icon, _sel.contains(item.label)),
        for (final c in customs)
          _chip(c, Icons.favorite_border_rounded, true, isCustom: true),
        if (withAddOwn) _addOwnChip(),
      ],
    );
  }

  // ─── Single chip ──────────────────────────────────────────────────────────
  Widget _chip(String label, IconData icon, bool sel, {bool isCustom = false}) {
    _ensureChipCtrl(label);
    final ctrl = _chipCtrl[label]!;
    final scaleA = CurvedAnimation(parent: ctrl, curve: Curves.easeOutBack)
        .drive(Tween(begin: 0.78, end: 1.0));

    return ScaleTransition(
      scale: scaleA,
      child: GestureDetector(
        onTap: () => _toggle(label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          // ── KEY FIX: generous padding so chips look substantial ──
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: sel ? _C.chipSelBg : _C.chipBg,
            borderRadius: BorderRadius.circular(50), // fully pill-shaped
            border: Border.all(
              color: sel ? _C.chipSelBorder : _C.chipBorder,
              width: 1.2,
            ),
            boxShadow: sel
                ? [BoxShadow(
                    color: _C.chipSelGlow,
                    blurRadius: 14,
                    offset: const Offset(0, 3),
                  )]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Icon(icon,
                size: 18,
                color: sel
                    ? _C.accent.withOpacity(0.95)
                    : _C.textChip.withOpacity(0.55),
              ),
              const SizedBox(width: 8),
              // Label
              Text(label,
                style: TextStyle(
                  fontSize: 15,           // ← up from 13.5
                  fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                  color: sel ? _C.textChipSel : _C.textChip,
                  height: 1,
                ),
              ),
              // Check mark
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                child: sel
                    ? Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: Container(
                          width: 18, height: 18,
                          decoration: const BoxDecoration(
                            color: _C.checkCircle,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded,
                              size: 11, color: Colors.white),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── "Add your own" chip ──────────────────────────────────────────────────
  Widget _addOwnChip() => GestureDetector(
    onTap: _addCustomSheet,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0x07FFFFFF),
        borderRadius: BorderRadius.circular(50),
        // Dashed border via painter
      ),
      child: CustomPaint(
        painter: _DashedPill(
          color: _C.textMuted.withOpacity(0.35),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20, height: 20,
              decoration: BoxDecoration(
                color: _C.textMuted.withOpacity(0.15),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _C.textMuted.withOpacity(0.25), width: 1),
              ),
              child: const Icon(Icons.add_rounded, size: 13,
                  color: _C.textSub),
            ),
            const SizedBox(width: 9),
            const Text('Add your own',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: _C.textSub,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // ─── Bottom panel ─────────────────────────────────────────────────────────
  Widget _bottomPanel(double bp) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              const Color(0xFF07080F).withOpacity(0.98),
              const Color(0xFF07080F).withOpacity(0.95),
              const Color(0xFF07080F).withOpacity(0.0),
            ],
            stops: const [0.0, 0.72, 1.0],
          ),
          border: const Border(
            top: BorderSide(color: Color(0x08FFFFFF), width: 0.5),
          ),
        ),
        padding: EdgeInsets.fromLTRB(20, 18, 20, bp + 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Tray
            SlideTransition(
              position: _trayA,
              child: AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child: _sel.isNotEmpty ? _tray() : const SizedBox.shrink(),
              ),
            ),
            // Spacer between tray and CTA
            if (_sel.isNotEmpty) const SizedBox(height: 14),

            // Helper text
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _canGo ? 0.0 : 1.0,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _sel.isEmpty
                      ? 'Select at least 3 to continue'
                      : 'Select ${3 - _sel.length.clamp(0, 3)} more to continue',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13, color: _C.textMuted,
                    fontWeight: FontWeight.w400),
                ),
              ),
            ),

            // CTA
            ScaleTransition(
              scale: _ctaA,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _canGo ? 1.0 : 0.42,
                child: _GradientButton(
                  label: _loading
                      ? ''
                      : _canGo ? 'Continue' : 'Select at least 3',
                  loading: _loading,
                  onTap: (_loading || !_canGo) ? null : _save,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // ─── Selection tray ───────────────────────────────────────────────────────
  Widget _tray() {
    final n = _sel.length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: _C.trayBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _C.trayBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("You've selected $n",
                style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600,
                  color: _C.textMuted, letterSpacing: 0.2)),
              GestureDetector(
                onTap: () => setState(() {
                  for (final i in _sel) _chipCtrl[i]?.reverse();
                  _sel.clear();
                }),
                child: const Text('Clear all',
                  style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600,
                    color: _C.accent)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7, runSpacing: 7,
            children: _sel.map(_trayPill).toList(),
          ),
        ],
      ),
    );
  }

  Widget _trayPill(String label) => Container(
    padding: const EdgeInsets.only(left: 12, right: 8, top: 6, bottom: 6),
    decoration: BoxDecoration(
      color: _C.trayPillBg,
      borderRadius: BorderRadius.circular(50),
      border: Border.all(color: _C.trayPillBorder, width: 0.8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
          style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600,
            color: _C.trayPillText)),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: () => _toggle(label),
          child: Container(
            width: 18, height: 18,
            decoration: BoxDecoration(
              color: _C.accent.withOpacity(0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.close_rounded, size: 11,
              color: _C.trayPillText.withOpacity(0.80)),
          ),
        ),
      ],
    ),
  );
}

// ─── Gradient CTA button ──────────────────────────────────────────────────────
class _GradientButton extends StatelessWidget {
  final String   label;
  final VoidCallback? onTap;
  final bool     loading;

  const _GradientButton({
    required this.label,
    this.onTap,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 58,           // ← taller, more presence
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_C.accent, _C.accentMid, _C.accentEnd],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(29),
        boxShadow: onTap != null
            ? [
                BoxShadow(color: _C.accentGlow.withOpacity(0.50),
                    blurRadius: 24, offset: const Offset(0, 6)),
                BoxShadow(color: _C.accentGlow.withOpacity(0.20),
                    blurRadius: 40, spreadRadius: 4),
              ]
            : null,
      ),
      child: Stack(
        children: [
          // Top sheen
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(29),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(0.11),
                    Colors.transparent,
                  ],
                  stops: const [0, 0.5],
                ),
              ),
            ),
          ),
          Center(
            child: loading
                ? const SizedBox(width: 22, height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: Colors.white))
                : Text(label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,           // ← bigger label
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    )),
          ),
        ],
      ),
    ),
  );
}

// ─── Dashed pill border painter ───────────────────────────────────────────────
class _DashedPill extends CustomPainter {
  final Color color;
  const _DashedPill({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const radius = 50.0;
    const dw = 4.5, dg = 3.5;

    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        const Radius.circular(radius),
      ));

    final dashed = Path();
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        dashed.addPath(m.extractPath(d, d + dw), Offset.zero);
        d += dw + dg;
      }
    }
    canvas.drawPath(dashed, p);
  }

  @override
  bool shouldRepaint(_DashedPill o) => o.color != color;
}