import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:love_battle/core/theme/app_colors.dart';
import 'package:love_battle/core/theme/theme.dart';
import 'package:love_battle/core/theme/theme_extensions.dart';

/// Premium letter-composition screen for sending a [Khat] (replaces Spark dialog).
///
/// Presentation-only — returns the composed message via [Navigator.pop] when sent.
class KhatComposeScreen extends StatefulWidget {
  const KhatComposeScreen({
    super.key,
    required this.recipientName,
    this.recipientPhotoUrl,
  });

  final String recipientName;
  final String? recipientPhotoUrl;

  @override
  State<KhatComposeScreen> createState() => _KhatComposeScreenState();
}

class _KhatComposeScreenState extends State<KhatComposeScreen>
    with TickerProviderStateMixin {
  static const int _charLimit = 150;
  static const Duration _entranceDuration = Duration(milliseconds: 550);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  late final AnimationController _entranceCtrl;
  late final Animation<double> _bgGlowAnim;
  late final Animation<double> _cardFadeAnim;
  late final Animation<Offset> _cardSlideAnim;
  late final Animation<double> _textRevealAnim;

  late final AnimationController _breathCtrl;
  late final AnimationController _focusGlowCtrl;
  late final AnimationController _sendSequenceCtrl;

  bool _isSending = false;
  bool _isFocused = false;
  int _charCount = 0;

  @override
  void initState() {
    super.initState();

    _entranceCtrl = AnimationController(
      vsync: this,
      duration: _entranceDuration,
    );

    _bgGlowAnim = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOutCubic),
    );
    _cardFadeAnim = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.20, 0.55, curve: Curves.easeOut),
    );
    _cardSlideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.40, 0.75, curve: Curves.easeOutCubic),
    ));
    _textRevealAnim = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.60, 1.0, curve: Curves.easeOutCubic),
    );

    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    _focusGlowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );

    _sendSequenceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..addStatusListener(_onSendSequenceComplete);

    _focusNode.addListener(_onFocusChanged);
    _controller.addListener(_onTextChanged);

    _entranceCtrl.forward();
  }

  void _onFocusChanged() {
    final focused = _focusNode.hasFocus;
    if (focused == _isFocused) return;
    setState(() => _isFocused = focused);
    if (focused) {
      _focusGlowCtrl.forward();
    } else {
      _focusGlowCtrl.reverse();
    }
  }

  void _onTextChanged() {
    final count = _controller.text.length;
    if (count != _charCount) {
      setState(() => _charCount = count);
    }
  }

  void _onSendSequenceComplete(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    final message = _controller.text.trim();
    Navigator.of(context).pop(message);
  }

  bool get _canSend =>
      !_isSending &&
      _controller.text.trim().isNotEmpty &&
      _charCount <= _charLimit;

  Future<void> _handleSend() async {
    if (!_canSend) return;

    HapticFeedback.mediumImpact();
    setState(() => _isSending = true);
    _focusNode.unfocus();
    await _sendSequenceCtrl.forward(from: 0);
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _breathCtrl.dispose();
    _focusGlowCtrl.dispose();
    _sendSequenceCtrl.dispose();
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final isCompact = mq.size.height < 700;
    final bottomInset = mq.viewInsets.bottom;

    return PopScope(
      canPop: !_isSending,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.background,
        body: Stack(
          fit: StackFit.expand,
          children: [
            _AmbientBackground(
              isDark: isDark,
              glowOpacity: _bgGlowAnim,
            ),
            FadeTransition(
              opacity: Tween<double>(begin: 1, end: 0).animate(
                CurvedAnimation(
                  parent: _sendSequenceCtrl,
                  curve: const Interval(0.55, 1.0, curve: Curves.easeIn),
                ),
              ),
              child: SafeArea(
                child: FadeTransition(
                  opacity: _cardFadeAnim,
                  child: SlideTransition(
                    position: _cardSlideAnim,
                    child: AnimatedPadding(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.only(bottom: bottomInset),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(context, isCompact: isCompact),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                return SingleChildScrollView(
                                  physics: const ClampingScrollPhysics(),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isCompact ? 18 : 24,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: constraints.maxHeight,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(height: isCompact ? 8 : 16),
                                        _KhatLetterCard(
                                          recipientName: widget.recipientName,
                                          recipientPhotoUrl:
                                              widget.recipientPhotoUrl,
                                          controller: _controller,
                                          focusNode: _focusNode,
                                          charCount: _charCount,
                                          charLimit: _charLimit,
                                          isFocused: _isFocused,
                                          isSending: _isSending,
                                          breathCtrl: _breathCtrl,
                                          focusGlowCtrl: _focusGlowCtrl,
                                          sendSequenceCtrl: _sendSequenceCtrl,
                                          textRevealAnim: _textRevealAnim,
                                          isCompact: isCompact,
                                        ),
                                        SizedBox(height: isCompact ? 20 : 28),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              isCompact ? 18 : 24,
                              0,
                              isCompact ? 18 : 24,
                              isCompact ? 14 : 20,
                            ),
                            child: _AnimatedSendButton(
                              label: 'Send Khat 💌',
                              enabled: _canSend,
                              onPressed: _handleSend,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _FloatingLetterAnimation(controller: _sendSequenceCtrl),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, {required bool isCompact}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 8 : 12,
        isCompact ? 4 : 8,
        isCompact ? 16 : 24,
        isCompact ? 8 : 12,
      ),
      child: Row(
        children: [
          _BackButton(
            onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Khat',
                  style: AppThemeKit.headlineSmall(context),
                ),
                const SizedBox(height: 2),
                Text(
                  'Some feelings deserve words.',
                  style: AppThemeKit.subtitle(context).copyWith(
                    fontSize: isCompact ? 13 : 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Ambient background
// ─────────────────────────────────────────────────────────────────────────────

class _AmbientBackground extends StatelessWidget {
  const _AmbientBackground({
    required this.isDark,
    required this.glowOpacity,
  });

  final bool isDark;
  final Animation<double> glowOpacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  colors.background,
                  Color.lerp(colors.background, colors.secondary, 0.12)!,
                  colors.background,
                ]
              : [
                  colors.background,
                  Color.lerp(colors.background, colors.primary, 0.08)!,
                  Color.lerp(colors.background, colors.secondary, 0.06)!,
                  colors.background,
                ],
        ),
      ),
      child: AnimatedBuilder(
        animation: glowOpacity,
        builder: (context, _) {
          final strength = glowOpacity.value;
          return Stack(
            children: [
              Positioned(
                top: -80,
                right: -40,
                child: Opacity(
                  opacity: strength,
                  child: _GlowOrb(
                    color: colors.primary,
                    size: 220,
                    opacity: isDark ? 0.14 : 0.10,
                  ),
                ),
              ),
              Positioned(
                bottom: 120,
                left: -60,
                child: Opacity(
                  opacity: strength,
                  child: _GlowOrb(
                    color: colors.secondary,
                    size: 260,
                    opacity: isDark ? 0.12 : 0.08,
                  ),
                ),
              ),
              Positioned(
                top: mqHeight(context) * 0.35,
                left: mqWidth(context) * 0.5 - 100,
                child: Opacity(
                  opacity: strength * 0.6,
                  child: _GlowOrb(
                    color: colors.primary,
                    size: 200,
                    opacity: isDark ? 0.10 : 0.07,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double mqHeight(BuildContext context) => MediaQuery.sizeOf(context).height;
  double mqWidth(BuildContext context) => MediaQuery.sizeOf(context).width;
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.color,
    required this.size,
    required this.opacity,
  });

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Back button
// ─────────────────────────────────────────────────────────────────────────────

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: colors.surface.withValues(alpha: isDark ? 0.18 : 0.72),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: colors.textPrimary
                .withValues(alpha: onPressed == null ? 0.4 : 0.9),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Recipient avatar
// ─────────────────────────────────────────────────────────────────────────────

class _RecipientAvatar extends StatelessWidget {
  const _RecipientAvatar({this.photoUrl});

  final String? photoUrl;

  static const double _size = 52;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final url = photoUrl?.trim() ?? '';
    final hasPhoto = url.isNotEmpty;

    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: hasPhoto
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.primary.withValues(alpha: isDark ? 0.35 : 0.22),
                  colors.secondary.withValues(alpha: isDark ? 0.28 : 0.18),
                ],
              ),
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.45 : 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: isDark ? 0.25 : 0.16),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: hasPhoto
            ? Image.network(
                url,
                width: _size,
                height: _size,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _fallbackIcon(colors),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _fallbackIcon(colors);
                },
              )
            : _fallbackIcon(colors),
      ),
    );
  }

  Widget _fallbackIcon(AppColors colors) {
    return Center(
      child: Icon(
        Icons.person_rounded,
        size: 26,
        color: colors.textSecondary.withValues(alpha: 0.75),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Letter card
// ─────────────────────────────────────────────────────────────────────────────

class _KhatLetterCard extends StatelessWidget {
  const _KhatLetterCard({
    required this.recipientName,
    required this.recipientPhotoUrl,
    required this.controller,
    required this.focusNode,
    required this.charCount,
    required this.charLimit,
    required this.isFocused,
    required this.isSending,
    required this.breathCtrl,
    required this.focusGlowCtrl,
    required this.sendSequenceCtrl,
    required this.textRevealAnim,
    required this.isCompact,
  });

  final String recipientName;
  final String? recipientPhotoUrl;
  final TextEditingController controller;
  final FocusNode focusNode;
  final int charCount;
  final int charLimit;
  final bool isFocused;
  final bool isSending;
  final AnimationController breathCtrl;
  final AnimationController focusGlowCtrl;
  final AnimationController sendSequenceCtrl;
  final Animation<double> textRevealAnim;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final breathScale = Tween<double>(begin: 1.0, end: 1.006).animate(
      CurvedAnimation(parent: breathCtrl, curve: Curves.easeInOut),
    );
    final breathLift = Tween<double>(begin: 0, end: -2).animate(
      CurvedAnimation(parent: breathCtrl, curve: Curves.easeInOut),
    );

    final sendLift = Tween<double>(begin: 0, end: -18).animate(
      CurvedAnimation(
        parent: sendSequenceCtrl,
        curve: const Interval(0.0, 0.18, curve: Curves.easeOutCubic),
      ),
    );
    final sendScale = Tween<double>(begin: 1.0, end: 0.82).animate(
      CurvedAnimation(
        parent: sendSequenceCtrl,
        curve: const Interval(0.12, 0.38, curve: Curves.easeInCubic),
      ),
    );
    final sendOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: sendSequenceCtrl,
        curve: const Interval(0.30, 0.55, curve: Curves.easeIn),
      ),
    );

    final focusGlow = CurvedAnimation(
      parent: focusGlowCtrl,
      curve: Curves.easeOutCubic,
    );

    return AnimatedBuilder(
      animation: Listenable.merge(
        [breathCtrl, sendSequenceCtrl, focusGlowCtrl, textRevealAnim],
      ),
      builder: (context, _) {
        final lift = isSending ? sendLift.value : breathLift.value;
        final scale = isSending ? sendScale.value : breathScale.value;
        final opacity = isSending ? sendOpacity.value : 1.0;
        final glowStrength = isFocused ? focusGlow.value : 0.0;
        final reveal = textRevealAnim.value;

        return Transform.translate(
          offset: Offset(0, lift),
          child: Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity,
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: 480,
                  minHeight: isCompact ? 280 : 320,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color:
                          colors.primary.withValues(alpha: isDark ? 0.22 : 0.14),
                      blurRadius: 36,
                      spreadRadius: -4,
                      offset: const Offset(0, 16),
                    ),
                    BoxShadow(
                      color: colors.textPrimary
                          .withValues(alpha: isDark ? 0.28 : 0.06),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  colors.surface.withValues(alpha: 0.55),
                                  colors.primary.withValues(alpha: 0.08),
                                  colors.secondary.withValues(alpha: 0.10),
                                ]
                              : [
                                  colors.surface.withValues(alpha: 0.88),
                                  colors.primary.withValues(alpha: 0.06),
                                  colors.secondary.withValues(alpha: 0.05),
                                ],
                        ),
                        border: Border.all(
                          color: Color.lerp(
                            colors.border
                                .withValues(alpha: isDark ? 0.35 : 0.55),
                            colors.primary.withValues(alpha: 0.65),
                            glowStrength,
                          )!,
                          width: 1.2 + glowStrength * 0.6,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isCompact ? 20 : 26,
                          isCompact ? 22 : 28,
                          isCompact ? 20 : 26,
                          isCompact ? 18 : 22,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FadeTransition(
                              opacity: textRevealAnim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.06),
                                  end: Offset.zero,
                                ).animate(textRevealAnim),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Center(
                                      child: _RecipientAvatar(
                                        photoUrl: recipientPhotoUrl,
                                      ),
                                    ),
                                    SizedBox(height: isCompact ? 14 : 18),
                                    Text(
                                      'Dear $recipientName,',
                                      style: AppThemeKit.headlineSmall(context)
                                          .copyWith(
                                        fontSize: isCompact ? 20 : 22,
                                        fontStyle: FontStyle.italic,
                                        color: colors.textPrimary
                                            .withValues(alpha: 0.92),
                                      ),
                                    ),
                                    SizedBox(height: isCompact ? 12 : 14),
                                    _LetterDivider(isCompact: isCompact),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: isCompact ? 14 : 18),
                            Opacity(
                              opacity: reveal,
                              child: Transform.translate(
                                offset: Offset(0, 8 * (1 - reveal)),
                                child: _LetterTextField(
                                  controller: controller,
                                  focusNode: focusNode,
                                  enabled: !isSending,
                                  isCompact: isCompact,
                                  glowStrength: glowStrength,
                                ),
                              ),
                            ),
                            SizedBox(height: isCompact ? 10 : 14),
                            Opacity(
                              opacity: reveal,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '$charCount / $charLimit',
                                  style: AppThemeKit.caption(context).copyWith(
                                    color: charCount >= charLimit
                                        ? colors.primary
                                        : colors.textSecondary
                                            .withValues(alpha: 0.75),
                                    fontWeight: charCount >= charLimit
                                        ? FontWeight.w500
                                        : FontWeight.w300,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LetterDivider extends StatelessWidget {
  const _LetterDivider({required this.isCompact});

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.border.withValues(alpha: isDark ? 0.15 : 0.25),
                  colors.primary.withValues(alpha: isDark ? 0.35 : 0.28),
                  colors.secondary.withValues(alpha: isDark ? 0.25 : 0.20),
                  colors.border.withValues(alpha: isDark ? 0.10 : 0.18),
                ],
                stops: const [0.0, 0.35, 0.65, 1.0],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 10),
          child: Icon(
            Icons.favorite_rounded,
            size: isCompact ? 8 : 9,
            color: colors.primary.withValues(alpha: isDark ? 0.45 : 0.38),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.border.withValues(alpha: isDark ? 0.10 : 0.18),
                  colors.secondary.withValues(alpha: isDark ? 0.25 : 0.20),
                  colors.primary.withValues(alpha: isDark ? 0.35 : 0.28),
                  colors.border.withValues(alpha: isDark ? 0.15 : 0.25),
                ],
                stops: const [0.0, 0.35, 0.65, 1.0],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LetterTextField extends StatelessWidget {
  const _LetterTextField({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.isCompact,
    required this.glowStrength,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool isCompact;
  final double glowStrength;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: colors.textPrimary.withValues(alpha: isDark ? 0.06 : 0.03),
        border: Border.all(
          color: Color.lerp(
            colors.border.withValues(alpha: isDark ? 0.25 : 0.45),
            colors.secondary.withValues(alpha: 0.55),
            glowStrength,
          )!,
          width: 1 + glowStrength * 0.8,
        ),
        boxShadow: glowStrength > 0
            ? [
                BoxShadow(
                  color:
                      colors.primary.withValues(alpha: 0.18 * glowStrength),
                  blurRadius: 14 + 10 * glowStrength,
                  spreadRadius: -2,
                ),
                BoxShadow(
                  color:
                      colors.secondary.withValues(alpha: 0.12 * glowStrength),
                  blurRadius: 20,
                  spreadRadius: -4,
                ),
              ]
            : null,
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        enabled: enabled,
        maxLength: 150,
        maxLines: isCompact ? 5 : 6,
        minLines: isCompact ? 4 : 5,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        style: AppThemeKit.bodyLarge(context).copyWith(
          fontSize: isCompact ? 15 : 16,
          height: 1.45,
          color: colors.textPrimary.withValues(alpha: 0.95),
        ),
        decoration: InputDecoration(
          hintText: 'Pour your heart onto the page…',
          hintStyle: AppThemeKit.placeholderText(context).copyWith(
            fontSize: isCompact ? 14 : 15,
            color: colors.textSecondary.withValues(alpha: 0.55),
          ),
          border: InputBorder.none,
          counterText: '',
          contentPadding: EdgeInsets.symmetric(
            horizontal: isCompact ? 14 : 16,
            vertical: isCompact ? 12 : 14,
          ),
        ),
        inputFormatters: [
          LengthLimitingTextInputFormatter(150),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Send button
// ─────────────────────────────────────────────────────────────────────────────

class _AnimatedSendButton extends StatefulWidget {
  const _AnimatedSendButton({
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_AnimatedSendButton> createState() => _AnimatedSendButtonState();
}

class _AnimatedSendButtonState extends State<_AnimatedSendButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _pressScale;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _pressScale = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  Future<void> _onTapDown(TapDownDetails _) async {
    if (!widget.enabled) return;
    HapticFeedback.lightImpact();
    await _pressCtrl.forward();
  }

  Future<void> _onTapUp(TapUpDetails _) async {
    if (!widget.enabled) return;
    await _pressCtrl.reverse();
    widget.onPressed();
  }

  Future<void> _onTapCancel() async {
    await _pressCtrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = widget.enabled;

    return ScaleTransition(
      scale: _pressScale,
      child: GestureDetector(
        onTapDown: enabled ? _onTapDown : null,
        onTapUp: enabled ? _onTapUp : null,
        onTapCancel: enabled ? _onTapCancel : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: enabled ? 1 : 0.45,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: enabled
                  ? colors.primaryGradient
                  : LinearGradient(
                      colors: [
                        colors.textSecondary.withValues(alpha: 0.35),
                        colors.textSecondary.withValues(alpha: 0.25),
                      ],
                    ),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color:
                            colors.primary.withValues(alpha: isDark ? 0.35 : 0.28),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: colors.secondary
                            .withValues(alpha: isDark ? 0.20 : 0.14),
                        blurRadius: 28,
                        spreadRadius: -6,
                        offset: const Offset(0, 14),
                      ),
                    ]
                  : null,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: Center(
                child: Text(
                  widget.label,
                  style: AppThemeKit.labelMedium(context).copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: enabled
                        ? colors.surface.withValues(alpha: 0.98)
                        : colors.textSecondary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Folded letter send animation
// ─────────────────────────────────────────────────────────────────────────────

class _FloatingLetterAnimation extends StatelessWidget {
  const _FloatingLetterAnimation({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final mq = MediaQuery.of(context);
    final centerY = mq.size.height * 0.42;

    final letterFade = CurvedAnimation(
      parent: controller,
      curve: const Interval(0.22, 0.40, curve: Curves.easeOut),
    );
    final letterScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.22, 0.42, curve: Curves.elasticOut),
      ),
    );
    final letterFly = Tween<double>(begin: 0, end: -mq.size.height * 0.55)
        .animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.42, 0.88, curve: Curves.easeInCubic),
      ),
    );
    final letterRotate = Tween<double>(begin: -0.06, end: 0.10).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.42, 0.88, curve: Curves.easeInOut),
      ),
    );
    final trailOpacity = Tween<double>(begin: 0.6, end: 0).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.50, 0.90, curve: Curves.easeOut),
      ),
    );

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          if (controller.value <= 0.18) return const SizedBox.shrink();

          return Stack(
            fit: StackFit.expand,
            children: [
              if (trailOpacity.value > 0)
                Positioned(
                  left: mq.size.width * 0.5 - 40,
                  top: centerY + letterFly.value + 30,
                  child: Opacity(
                    opacity: trailOpacity.value * 0.5,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            colors.primary.withValues(alpha: 0.35),
                            colors.primary.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: mq.size.width * 0.5 - 36,
                top: centerY + letterFly.value,
                child: Opacity(
                  opacity: letterFade.value,
                  child: Transform.rotate(
                    angle: letterRotate.value * math.pi,
                    child: Transform.scale(
                      scale: letterScale.value,
                      child: _FoldedLetterIcon(colors: colors),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FoldedLetterIcon extends StatelessWidget {
  const _FoldedLetterIcon({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: colors.primaryGradient,
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: isDark ? 0.45 : 0.32),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: colors.secondary.withValues(alpha: isDark ? 0.30 : 0.20),
            blurRadius: 40,
            spreadRadius: -8,
          ),
        ],
      ),
      child: CustomPaint(
        painter: _FoldedLetterPainter(
          paperColor: colors.surface.withValues(alpha: 0.96),
          foldColor: colors.secondary.withValues(alpha: isDark ? 0.55 : 0.45),
          lineColor: colors.textSecondary.withValues(alpha: 0.35),
        ),
        child: Center(
          child: Icon(
            Icons.description_rounded,
            size: 30,
            color: colors.primary.withValues(alpha: 0.85),
          ),
        ),
      ),
    );
  }
}

class _FoldedLetterPainter extends CustomPainter {
  _FoldedLetterPainter({
    required this.paperColor,
    required this.foldColor,
    required this.lineColor,
  });

  final Color paperColor;
  final Color foldColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paperRect = Rect.fromLTWH(w * 0.22, h * 0.18, w * 0.56, h * 0.58);

    final paperPaint = Paint()..color = paperColor;
    final foldPaint = Paint()..color = foldColor;
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(
      RRect.fromRectAndRadius(paperRect, const Radius.circular(3)),
      paperPaint,
    );

    final foldPath = Path()
      ..moveTo(paperRect.right - paperRect.width * 0.28, paperRect.top)
      ..lineTo(paperRect.right, paperRect.top + paperRect.height * 0.22)
      ..lineTo(paperRect.right - paperRect.width * 0.28, paperRect.top)
      ..close();
    canvas.drawPath(foldPath, foldPaint);

    final lineY1 = paperRect.top + paperRect.height * 0.42;
    final lineY2 = paperRect.top + paperRect.height * 0.58;
    final lineX1 = paperRect.left + 6;
    final lineX2 = paperRect.right - 10;
    canvas.drawLine(Offset(lineX1, lineY1), Offset(lineX2, lineY1), linePaint);
    canvas.drawLine(Offset(lineX1, lineY2), Offset(lineX2 * 0.85, lineY2), linePaint);
  }

  @override
  bool shouldRepaint(covariant _FoldedLetterPainter oldDelegate) =>
      paperColor != oldDelegate.paperColor ||
      foldColor != oldDelegate.foldColor ||
      lineColor != oldDelegate.lineColor;
}
