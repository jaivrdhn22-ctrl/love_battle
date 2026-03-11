import 'dart:math';

import 'package:flutter/material.dart';

/// Ultra-light Spotify-style equalizer (4 bars) for small UI affordances.
///
/// - Uses a single [AnimationController] with [repeat()]
/// - Updates bar target heights only once per cycle (no heavy rebuild loops)
/// - Each bar animates via [AnimatedContainer]
class MusicEqualizer extends StatefulWidget {
  const MusicEqualizer({
    super.key,
    this.barCount = 4,
    this.barWidth = 3,
    this.barSpacing = 2,
    this.minBarHeight = 4,
    this.maxBarHeight = 14,
    this.color = Colors.white,
  }) : assert(barCount > 0),
       assert(minBarHeight > 0),
       assert(maxBarHeight >= minBarHeight);

  final int barCount;
  final double barWidth;
  final double barSpacing;
  final double minBarHeight;
  final double maxBarHeight;
  final Color color;

  @override
  State<MusicEqualizer> createState() => _MusicEqualizerState();
}

class _MusicEqualizerState extends State<MusicEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final Random _rng = Random();

  late List<double> _heights;
  late List<int> _durationsMs;
  double _lastValue = 0.0;

  @override
  void initState() {
    super.initState();

    _heights = List<double>.filled(widget.barCount, widget.minBarHeight);
    _durationsMs = List<int>.filled(widget.barCount, 300);
    _randomizeBars();

    // A single repeating ticker. Heights change once per loop; AnimatedContainer
    // handles interpolation on the GPU-friendly render pipeline.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(_onTick);

    _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant MusicEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.barCount != widget.barCount ||
        oldWidget.minBarHeight != widget.minBarHeight ||
        oldWidget.maxBarHeight != widget.maxBarHeight) {
      _heights = List<double>.filled(widget.barCount, widget.minBarHeight);
      _durationsMs = List<int>.filled(widget.barCount, 300);
      _randomizeBars();
    }
  }

  void _onTick() {
    // Detect loop boundary without relying on status callbacks (repeat() never
    // completes). When value wraps from ~1 → 0, refresh targets once.
    final v = _controller.value;
    if (v < _lastValue) {
      if (mounted) setState(_randomizeBars);
    }
    _lastValue = v;
  }

  void _randomizeBars() {
    for (int i = 0; i < widget.barCount; i++) {
      _heights[i] = _lerp(
        widget.minBarHeight,
        widget.maxBarHeight,
        _rng.nextDouble(),
      );
      _durationsMs[i] = 200 + _rng.nextInt(201); // 200–400ms
    }
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void dispose() {
    _controller
      ..removeListener(_onTick)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double totalWidth = widget.barCount * widget.barWidth +
        (widget.barCount - 1) * widget.barSpacing;

    return RepaintBoundary(
      child: SizedBox(
        width: totalWidth,
        height: widget.maxBarHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List<Widget>.generate(widget.barCount, (i) {
            return Padding(
              padding: EdgeInsets.only(
                right: i == widget.barCount - 1 ? 0 : widget.barSpacing,
              ),
              child: AnimatedContainer(
                duration: Duration(milliseconds: _durationsMs[i]),
                curve: Curves.easeInOut,
                width: widget.barWidth,
                height: _heights[i],
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(widget.barWidth),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}


