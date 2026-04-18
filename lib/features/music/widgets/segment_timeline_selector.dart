import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/theme.dart';

/// Production-grade Instagram-style music segment timeline selector.
/// 
/// Features:
/// - Fixed 15-second window centered
/// - Waveform scrolls underneath
/// - Drag gestures to move segment
/// - Synthetic waveform with pink gradient for active window
/// - Performance optimized with pre-generated waveform
class SegmentTimelineSelector extends StatefulWidget {
  const SegmentTimelineSelector({
    super.key,
    required this.totalDuration,
    required this.segmentDurationMs,
    required this.startMs,
    required this.onChanged,
    required this.isPlaying,
  });

  final Duration totalDuration;
  final int segmentDurationMs;
  final int startMs;
  final ValueChanged<int> onChanged;
  final bool isPlaying;

  @override
  State<SegmentTimelineSelector> createState() => _SegmentTimelineSelectorState();
}

class _SegmentTimelineSelectorState extends State<SegmentTimelineSelector>
    with SingleTickerProviderStateMixin {
  static const double _height = 120.0;
  static const double _barWidth = 3.0;
  static const double _barSpacing = 2.0;

  late List<double> _waveformHeights;
  late AnimationController _scaleController;
  double _dragStartX = 0.0;
  int _dragStartMs = 0;
  double _widgetWidth = 0.0;

  @override
  void initState() {
    super.initState();
    _generateWaveform();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    if (widget.isPlaying) {
      _scaleController.forward();
    }
  }

  @override
  void didUpdateWidget(SegmentTimelineSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalDuration != widget.totalDuration) {
      _generateWaveform();
    }
    if (oldWidget.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _scaleController.forward();
      } else {
        _scaleController.reverse();
      }
    }
  }

  void _generateWaveform() {
    final totalMs = widget.totalDuration.inMilliseconds;
    final barCount = (totalMs / 100).round(); // One bar per 100ms
    _waveformHeights = List.generate(barCount, (index) {
      final seed = (totalMs + index * 100).toDouble();
      final random = math.Random(seed.toInt());
      return 20.0 + random.nextDouble() * 80.0;
    });
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _onDragStart(DragStartDetails details) {
    _dragStartX = details.localPosition.dx;
    _dragStartMs = widget.startMs;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_widgetWidth <= 0) return;
    
    final totalMs = widget.totalDuration.inMilliseconds;
    final maxStart = (totalMs - widget.segmentDurationMs).clamp(0, double.infinity).toInt();
    
    if (maxStart <= 0) return;

    final dragDelta = details.localPosition.dx - _dragStartX;

    // 🔥 Convert drag to time using TOTAL width properly
    final deltaRatio = dragDelta / _widgetWidth;
    final msDelta = (deltaRatio * totalMs).round();

    final newStart = (_dragStartMs + msDelta)
        .clamp(0, maxStart)
        .toInt();
    
    if (newStart != widget.startMs) {
      widget.onChanged(newStart);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.totalDuration.inMilliseconds;

    return LayoutBuilder(
      builder: (context, constraints) {
        final widgetWidth = constraints.maxWidth;
        _widgetWidth = widgetWidth;
        
        final windowWidth = (widgetWidth * widget.segmentDurationMs) / totalMs;
        final centerX = widgetWidth / 2;
        final windowLeft = centerX - windowWidth / 2;
        final windowRight = centerX + windowWidth / 2;

        return GestureDetector(
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onDragUpdate,
          child: AnimatedBuilder(
            animation: _scaleController,
            builder: (context, child) {
              final scale = 1.0 + (_scaleController.value * 0.02);
              return Transform.scale(
                scale: scale,
                child: Container(
                  height: _height,
                  decoration: BoxDecoration(
                    color: AppThemeKit.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      children: [
                        CustomPaint(
                          size: Size(widgetWidth, _height),
                          painter: _WaveformPainter(
                            waveformHeights: _waveformHeights,
                            totalMs: totalMs,
                            startMs: widget.startMs,
                            segmentDurationMs: widget.segmentDurationMs,
                            windowLeft: windowLeft,
                            windowRight: windowRight,
                            barWidth: _barWidth,
                            barSpacing: _barSpacing,
                          ),
                        ),
                        Positioned(
                          left: windowLeft,
                          width: windowWidth,
                          top: 0,
                          bottom: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: AppThemeKit.rosePink.withOpacity(0.5),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppThemeKit.rosePink.withOpacity(0.2),
                                  blurRadius: 8,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.waveformHeights,
    required this.totalMs,
    required this.startMs,
    required this.segmentDurationMs,
    required this.windowLeft,
    required this.windowRight,
    required this.barWidth,
    required this.barSpacing,
  });

  final List<double> waveformHeights;
  final int totalMs;
  final int startMs;
  final int segmentDurationMs;
  final double windowLeft;
  final double windowRight;
  final double barWidth;
  final double barSpacing;

  @override
  void paint(Canvas canvas, Size size) {
    if (waveformHeights.isEmpty) return;

    final screenWidth = size.width;
    final barCount = waveformHeights.length;
    final msPerBar = totalMs / barCount;
    final pixelsPerMs = screenWidth / totalMs;
    
    final centerX = screenWidth / 2;
    final windowStartMs = startMs;
    final windowEndMs = startMs + segmentDurationMs;
    final windowCenterMs = startMs + (segmentDurationMs / 2);

    for (int i = 0; i < barCount; i++) {
      final barMs = i * msPerBar;
      
      final barX = centerX + (barMs - windowCenterMs) * pixelsPerMs;
      
      if (barX + barWidth < 0 || barX > screenWidth) continue;

      final height = waveformHeights[i];
      final centerY = size.height / 2;
      final topY = centerY - height / 2;

      final isInWindow = barMs >= windowStartMs && barMs <= windowEndMs;
      
      Paint paint;
      if (isInWindow) {
        paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppThemeKit.rosePink,
              AppThemeKit.rosePinkDark,
            ],
          ).createShader(
            Rect.fromLTWH(barX, topY, barWidth, height),
          );
      } else {
        paint = Paint()
          ..color = AppThemeKit.surfaceVariant;
      }

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(barX, topY, barWidth, height),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) {
    return oldDelegate.waveformHeights != waveformHeights ||
        oldDelegate.startMs != startMs ||
        oldDelegate.windowLeft != windowLeft ||
        oldDelegate.windowRight != windowRight;
  }
}

