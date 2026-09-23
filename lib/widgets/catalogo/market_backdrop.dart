import 'package:flutter/material.dart';

class MarketBackdrop extends StatelessWidget {
  final Color primary;
  final Color secondary;
  final bool dark;
  const MarketBackdrop({
    super.key,
    required this.primary,
    required this.secondary,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: MarketPatternPainter(
          primary: primary.withValues(alpha: dark ? .12 : .08),
          secondary: secondary.withValues(alpha: dark ? .08 : .06),
          dark: dark,
        ),
      ),
    );
  }
}

class MarketPatternPainter extends CustomPainter {
  final Color primary;
  final Color secondary;
  final bool dark;
  MarketPatternPainter({
    required this.primary,
    required this.secondary,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.fill;
    p.color = primary;
    canvas.drawCircle(Offset(size.width - 20, 80), 90, p);
    p.color = secondary;
    canvas.drawCircle(Offset(-20, size.height - 120), 120, p);
    final line = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: .025)
      ..strokeWidth = 1;
    for (double y = 0; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant MarketPatternPainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.dark != dark;
}
