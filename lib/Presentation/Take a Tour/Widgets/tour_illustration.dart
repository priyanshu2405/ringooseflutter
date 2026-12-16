import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../Themes/app_color.dart';

/// An illustration inside a white circle with a dashed white ring around it.
class TourIllustration extends StatelessWidget {
  const TourIllustration({super.key, required this.image, required this.size});

  final String image;

  /// Outer diameter, including the dashed ring.
  final double size;

  @override
  Widget build(BuildContext context) {
    final gap = size * 0.04;

    return CustomPaint(
      painter: const _DashedRingPainter(color: AppColor.white),
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(gap),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColor.white,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: EdgeInsets.all(size * 0.03),
              child: Image.asset(image, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter({required this.color});

  final Color color;

  static const int _dashCount = 64;
  static const double _dashFraction = 0.55;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = (Offset.zero & size).deflate(paint.strokeWidth / 2);
    const step = 2 * math.pi / _dashCount;

    for (var i = 0; i < _dashCount; i++) {
      canvas.drawArc(rect, i * step, step * _dashFraction, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRingPainter oldDelegate) =>
      oldDelegate.color != color;
}
