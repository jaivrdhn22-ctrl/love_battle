import 'dart:math' as math;
import 'package:flutter/material.dart';

class CinematicScrubber extends StatefulWidget {
  const CinematicScrubber({
    super.key,
    required this.totalDuration,
    required this.segmentDurationMs,
    required this.startMs,
    required this.isPlaying,
    required this.onChanged,
    this.onDragEnd,
  });

  final Duration totalDuration;
  final int      segmentDurationMs;
  final int      startMs;
  final bool     isPlaying;
  final ValueChanged<int>? onDragEnd;
  final ValueChanged<int> onChanged;
  @override
  State<CinematicScrubber> createState() => _CinematicScrubberState();
}

class _CinematicScrubberState extends State<CinematicScrubber> {
  late final List<double> _bars;
  double? _dragStartX;
  int?    _dragStartMs;

  @override
  void initState() {
    super.initState();
    // Deterministic pseudo-random bars — looks like a real waveform
    final rng = math.Random(0xBEEF);
    _bars = List.generate(80, (i) {
      // Make it feel musical: grouped loud/quiet sections
      final section = (i / 80 * 6).floor();
      final base    = section.isEven ? 0.45 : 0.25;
      return base + rng.nextDouble() * 0.55;
    });
  }

  void _onDragStart(DragStartDetails d) {
    _dragStartX  = d.localPosition.dx;
    _dragStartMs = widget.startMs;
  }

  void _onDragUpdate(DragUpdateDetails d, double totalWidth) {
    if (_dragStartX == null) return;
    final delta    = d.localPosition.dx - _dragStartX!;
    final totalMs  = widget.totalDuration.inMilliseconds;
    final deltaMs  = (delta / totalWidth * totalMs).round();
    final newStart = (_dragStartMs! + deltaMs)
        .clamp(0, totalMs - widget.segmentDurationMs);
    widget.onChanged(newStart);
  }

  void _onDragEnd(DragEndDetails _) {
    widget.onDragEnd?.call(widget.startMs);
    _dragStartX  = null;
    _dragStartMs = null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      return GestureDetector(
        onHorizontalDragStart:  _onDragStart,
        onHorizontalDragUpdate: (d) => _onDragUpdate(d, w),
        onHorizontalDragEnd:    _onDragEnd,
        child: SizedBox(
          height: 72,
          width:  w,
          child: CustomPaint(
            painter: _WaveformPainter(
              bars:        _bars,
              totalMs:     widget.totalDuration.inMilliseconds,
              startMs:     widget.startMs,
              segmentMs:   widget.segmentDurationMs,
            ),
          ),
        ),
      );
    });
  }
}

// ─── Painter ─────────────────────────────────────────────────────────────────

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.bars,
    required this.totalMs,
    required this.startMs,
    required this.segmentMs,
  });

  final List<double> bars;
  final int totalMs;
  final int startMs;
  final int segmentMs;

  // Instagram gradient stops
  static const _igColors = [
    Color(0xFFFFD600), // yellow
    Color(0xFFFF7A00), // orange
    Color(0xFFFF0069), // hot pink
    Color(0xFFD300C4), // magenta
    Color(0xFF7638FA), // violet
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final count       = bars.length;
    const barW        = 3.5;
    const radius      = Radius.circular(2);
    final totalSpaceX = size.width - count * barW;
    final gap         = totalSpaceX / (count - 1);
    final step        = barW + gap;

    // Window geometry
    final winLeft  = (startMs / totalMs) * size.width;
    final winW     = (segmentMs / totalMs) * size.width;
    final winRight = winLeft + winW;
    final winRect  = Rect.fromLTWH(winLeft, 0, winW, size.height);
    final winRRect = RRect.fromRectAndRadius(winRect, const Radius.circular(12));

    // ── 1. Bars outside window (dim white) ──────────────────────────────────
    final dimPaint = Paint()
      ..color = const Color(0x44FFFFFF)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final x = i * step;
      final h = bars[i] * size.height * 0.76;
      final y = (size.height - h) / 2;
      final br = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, barW, h), radius);
      canvas.drawRRect(br, dimPaint);
    }

    // ── 2. Selection window: gradient fill ──────────────────────────────────
    final shader = const LinearGradient(
      colors: _igColors,
      begin:  Alignment.centerLeft,
      end:    Alignment.centerRight,
    ).createShader(winRect);

    canvas.drawRRect(winRRect, Paint()..shader = shader);

    // ── 3. Bars inside window: bright white, clipped ─────────────────────────
    final brightPaint = Paint()
      ..color = Colors.white.withOpacity(0.88)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.clipRRect(winRRect);

    for (int i = 0; i < count; i++) {
      final x = i * step;
      if (x + barW < winLeft || x > winRight) continue; // skip far bars
      final h  = bars[i] * size.height * 0.76;
      final y  = (size.height - h) / 2;
      final br = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, barW, h), radius);
      canvas.drawRRect(br, brightPaint);
    }

    canvas.restore();

    // ── 4. Window border: white stroke ──────────────────────────────────────
    canvas.drawRRect(
      winRRect,
      Paint()
        ..color       = Colors.white.withOpacity(0.80)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.startMs != startMs || old.segmentMs != segmentMs ||
      old.totalMs != totalMs;
}