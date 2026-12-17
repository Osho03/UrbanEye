import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const String _kScanPath =
    'M-1322.667,78C-1322.667,78,-448,83,-437.333,79.999C-388.482,66.257,-329.333,43,-306,3'
    'C-282.667,-37,-252,-163,-283.333,-163C-320.666,-163,-329.327,60.223,-280.667,61'
    'C-249.333,61.5,-240.667,-1.487,-222.196,-1.487C-220.667,-1.487,-221.333,-2,-221.333,-2'
    'C-221.333,-2,-230.175,2.301,-230.175,1.491C-248.667,16,-246.349,61,-216.667,61'
    'C-174,61,-182,-8,-200.667,-8C-218,-8,-210.666,40.5,-177.333,40.5'
    'C-150,40.5,-143.333,-8,-119.333,-8C-100,-8,-97.334,0.5,-97.334,0.5'
    'C-97.334,0.5,-98.75,-7.875,-118.917,-7.875C-145.588,-7.875,-152.893,34.114,-148,46.5'
    'C-142.667,60,-127.197,67.606,-111.333,45C-104.667,35.5,-105.333,20,-105.333,20'
    'C-105.333,20,-104.565,36.752,-100,48C-90.667,71,-68.667,55,-61.333,43.5'
    'C-55.526,34.392,-37,-7.75,-17.667,-7.75C-17.667,-7.875,-15.5,-7.375,-15.5,-7.375'
    'C-15.5,-7.375,-18.917,-7.688,-18.917,-7.625C-21.419,-7.469,-50.167,3.5,-50.167,35'
    'C-50.167,50.5,-41.667,58.279,-34.306,58.279C-18,58.279,-9.224,34.585,-8.667,33.75'
    'C5.666,12.25,47.334,-144.5,14.667,-144.5C-15.334,-144.5,-15.333,0.5,1.334,33'
    'C4.875,39.907,12,57.75,23.333,57.75C37.001,57.75,62.834,36.25,62.834,-17.75'
    'C62.834,-34.625,51.334,64,77.667,64C108.334,64,128.333,-13.25,139.333,-13.25'
    'C150.333,-13.25,141,56.75,145.333,56.75C149.666,56.75,175,-5,193.667,-5'
    'C209,-5,189.667,61,211.333,61C254.333,61,239.667,-6.75,283.667,-6.75'
    'C294.667,-6.75,303,2.25,303,2.25C303,2.25,293,-6.75,283.667,-6.75'
    'C251,-6.75,233.249,48.758,264.333,58.75C269,60.25,293.667,53.25,293.667,17.25'
    'C293.667,3.248,292.667,147.404,292.667,184.5C292.667,212.5,267.016,251.943,253.333,215'
    'C246.667,197,260,138,282.667,111.5C300.098,91.122,338.472,23.06,342.333,13.938'
    'C343.999,10,1286.671,12,1286.671,12';

Path _parsePath(String d) {
  final path = Path();
  final command = RegExp(r'([MC])\s*([^MC]+)', caseSensitive: false);
  for (final match in command.allMatches(d)) {
    final values = match.group(2)!
        .split(RegExp(r'[,\s]+'))
        .where((s) => s.isNotEmpty)
        .map(double.parse)
        .toList();
    if (match.group(1)!.toUpperCase() == 'M') {
      path.moveTo(values[0], values[1]);
      for (var i = 2; i + 1 < values.length; i += 2) {
        path.lineTo(values[i], values[i + 1]);
      }
    } else {
      for (var i = 0; i + 5 < values.length; i += 6) {
        path.cubicTo(values[i], values[i + 1], values[i + 2], values[i + 3],
            values[i + 4], values[i + 5]);
      }
    }
  }
  return path;
}

class _AiScanPainter extends CustomPainter {
  _AiScanPainter({required this.progress, required this.fade});

  final double progress;
  final double fade;

  static final Path _path = _parsePath(_kScanPath);
  static final List<ui.PathMetric> _metrics = _path.computeMetrics().toList();
  static final double _total =
      _metrics.fold(0.0, (sum, metric) => sum + metric.length);

  @override
  void paint(Canvas canvas, Size size) {
    if (_metrics.isEmpty || size.width <= 0 || size.height <= 0) return;

    final bounds = _path.getBounds();
    final scale = (size.width - 8) / bounds.width;
    final height = bounds.height * scale;
    final offsetY = (size.height - height) / 2;

    canvas.save();
    canvas.translate(4 - bounds.left * scale, offsetY - bounds.top * scale);
    canvas.scale(scale);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFB8282).withValues(alpha: fade),
          const Color(0xFFFB7CAA).withValues(alpha: fade),
          const Color(0xFFFB76D1).withValues(alpha: fade),
        ],
      ).createShader(bounds);

    var remaining = _total * progress.clamp(0.0, 1.0);
    for (final metric in _metrics) {
      if (remaining <= 0) break;
      final length = math.min(remaining, metric.length);
      canvas.drawPath(metric.extractPath(0, length), paint);
      remaining -= length;
    }

    if (progress > 0.01 && progress < 0.99) {
      final head = _metrics.last;
      final local = _total * progress - (_total - head.length);
      if (local >= 0 && local <= head.length) {
        final tangent = head.getTangentForOffset(local);
        if (tangent != null) {
          canvas.drawCircle(
            tangent.position,
            7,
            Paint()
              ..color = const Color(0xFFFB76D1).withValues(alpha: fade)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AiScanPainter old) =>
      old.progress != progress || old.fade != fade;
}

class AiScanAnimation extends StatefulWidget {
  const AiScanAnimation({super.key, this.height = 56});

  final double height;

  @override
  State<AiScanAnimation> createState() => _AiScanAnimationState();
}

class _AiScanAnimationState extends State<AiScanAnimation>
    with TickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final value = _controller.value;
        final progress = value < 0.82 ? value / 0.82 : 1.0;
        final fade = value < 0.82
            ? 1.0
            : (1 - (value - 0.82) / 0.18).clamp(0.0, 1.0);
        return SizedBox(
          width: double.infinity,
          height: widget.height,
          child: CustomPaint(painter: _AiScanPainter(progress: progress, fade: fade)),
        );
      },
    );
  }
}
