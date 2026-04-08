import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';

import '../../../../core/theme/theme_extensions.dart';
import '../../../../features/profile/models/profile_model.dart';
import '../../data/liked_you_repository.dart';

class LikedYouSection extends StatelessWidget {
  const LikedYouSection({super.key});

  static const Color _premiumPink = Color(0xFFFF6B9D);
  static const int _maxVisible = 6;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return StreamBuilder<List<AmityProfile>>(
      stream: LikedYouRepository().getLikedUsers(),
      builder: (context, snapshot) {
        final isLoading = !snapshot.hasData;
        final users = snapshot.data ?? [];

        return Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 30,
                      spreadRadius: 0,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: context.colors.textPrimary.withOpacity(0.08),
                      blurRadius: 30,
                      spreadRadius: 0,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: context.colors.textPrimary.withOpacity(0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
            gradient: isDark
                ? context.colors.accentGradient
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: [0.0, 0.45, 1.0],
                    colors: [
                      Color(0xFFFFFBFC),
                      Color(0xFFFFF3F7),
                      Color(0xFFFFEBF2),
                    ],
                  ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(context, theme, users, isLoading),
              const SizedBox(height: 14),
              if (isLoading)
                const _ShimmerAvatarRow()
              else if (users.isEmpty)
                _buildEmptyState(context, theme)
              else
                _buildAvatarList(context, users),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, ThemeData theme,
      List<AmityProfile> users, bool isLoading) {
    final subtitle = isLoading
        ? '✨ Discovering who likes you…'
        : users.isEmpty
            ? '✨ Be the first to make a move'
            : users.length == 1
                ? '✨ 1 person is interested in you'
                : '✨ ${users.length} people are interested in you';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Liked You 🔒',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: _premiumPink,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  Widget _buildAvatarList(BuildContext context, List<AmityProfile> users) {
    final visibleUsers = users.take(_maxVisible).toList();
    final overflow = users.length - _maxVisible;
    final itemCount = visibleUsers.length + (overflow > 0 ? 1 : 0);

    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        clipBehavior: Clip.hardEdge,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == visibleUsers.length && overflow > 0) {
            return _OverflowBadge(
              count: overflow,
              onTap: () => _showPremiumDialog(context),
            );
          }
          final imageUrl = visibleUsers[index].photoUrls.isNotEmpty
              ? visibleUsers[index].photoUrls.first
              : '';
          return _BlurredAvatar(
            imageUrl: imageUrl,
            onTap: () => _showPremiumDialog(context),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _premiumPink.withOpacity(0.08),
            ),
            child: const Center(
              child: Text('💫', style: TextStyle(fontSize: 16)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Keep swiping — your admirers are on their way',
              style: theme.textTheme.bodySmall?.copyWith(
                color: context.colors.textSecondary.withOpacity(0.75),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _showPremiumDialog(BuildContext context) {
    final theme = Theme.of(context);

    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: context.colors.surface,
          title: Text(
            'AMOR Premium',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: context.colors.textPrimary,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'See who liked you and unlock more powerful matching features. Premium is coming soon ✨',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: context.colors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => AppNavigator.pop(dialogContext),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: _premiumPink.withOpacity(0.6)),
                          foregroundColor: _premiumPink,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          textStyle: theme.textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        child: const Text('Notify Me'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextButton(
                        onPressed: () => AppNavigator.pop(dialogContext),
                        style: TextButton.styleFrom(
                          foregroundColor: context.colors.textSecondary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          textStyle: theme.textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w500),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Shimmer Loading Row ───────────────────────────────────────────────────────

class _ShimmerAvatarRow extends StatefulWidget {
  const _ShimmerAvatarRow();

  @override
  State<_ShimmerAvatarRow> createState() => _ShimmerAvatarRowState();
}

class _ShimmerAvatarRowState extends State<_ShimmerAvatarRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: AnimatedBuilder(
        animation: _opacity,
        builder: (context, _) {
          return Row(
            children: List.generate(4, (i) {
              final staggered =
                  (_opacity.value - i * 0.06).clamp(0.2, 1.0);
              return Padding(
                padding: EdgeInsets.only(right: i == 3 ? 0 : 10),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Opacity(
                    opacity: staggered,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.grey.shade200,
                            Colors.grey.shade300,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

// ─── Overflow Badge ────────────────────────────────────────────────────────────

class _OverflowBadge extends StatefulWidget {
  final int count;
  final VoidCallback onTap;

  const _OverflowBadge({required this.count, required this.onTap});

  @override
  State<_OverflowBadge> createState() => _OverflowBadgeState();
}

class _OverflowBadgeState extends State<_OverflowBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late final Animation<double> _glowOpacity;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _glowOpacity = Tween<double>(begin: 0.0, end: 0.22).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      height: 60,
      child: AnimatedBuilder(
        animation: _glowOpacity,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: LikedYouSection._premiumPink
                      .withOpacity(_glowOpacity.value),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: child,
          );
        },
        child: _TappableScale(
          onTap: widget.onTap,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  LikedYouSection._premiumPink.withOpacity(0.12),
                  LikedYouSection._premiumPink.withOpacity(0.22),
                ],
              ),
              border: Border.all(
                color: LikedYouSection._premiumPink.withOpacity(0.32),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Text(
                '+${widget.count}',
                style: const TextStyle(
                  color: LikedYouSection._premiumPink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Blurred Avatar ────────────────────────────────────────────────────────────

class _BlurredAvatar extends StatelessWidget {
  final VoidCallback onTap;
  final String imageUrl;

  const _BlurredAvatar({required this.onTap, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      width: 60,
      height: 60,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: LikedYouSection._premiumPink.withOpacity(0.16),
              blurRadius: 10,
              spreadRadius: 0,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildImage(),
              BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withOpacity(0.06),
                        Colors.black.withOpacity(0.20),
                      ],
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.colors.surface.withOpacity(0.18),
                    width: 1.0,
                  ),
                ),
              ),
              _TappableScale(
                onTap: onTap,
                child: ColoredBox(
                  color: Colors.transparent,
                  child: Center(
                    child: Icon(
                      Icons.lock_rounded,
                      color: isDark
                          ? Colors.white
                          : Colors.black.withOpacity(0.85),
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImage() {
    if (imageUrl.isEmpty) {
      return ColoredBox(
        color: Colors.grey.shade300,
        child: Icon(Icons.person, color: Colors.grey.shade500),
      );
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : ColoredBox(color: Colors.grey.shade200),
      errorBuilder: (context, error, _) => ColoredBox(
        color: Colors.grey.shade300,
        child: Icon(Icons.person, color: Colors.grey.shade500),
      ),
    );
  }
}

// ─── Tappable Scale Wrapper ────────────────────────────────────────────────────

class _TappableScale extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;

  const _TappableScale({required this.onTap, required this.child});

  @override
  State<_TappableScale> createState() => _TappableScaleState();
}

class _TappableScaleState extends State<_TappableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) => _controller.forward();

  void _onTapUp(TapUpDetails _) {
    _controller.reverse();
    widget.onTap();
  }

  void _onTapCancel() => _controller.reverse();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      behavior: HitTestBehavior.opaque,
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}