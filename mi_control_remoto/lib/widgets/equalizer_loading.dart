import 'package:flutter/material.dart';
import 'dart:math';

class EqualizerLoading extends StatefulWidget {
  final Color color;
  final double width;
  final double height;

  const EqualizerLoading({
    super.key,
    this.color = const Color(0xFF00C6FF),
    this.width = 60,
    this.height = 40,
  });

  @override
  State<EqualizerLoading> createState() => _EqualizerLoadingState();
}

class _EqualizerLoadingState extends State<EqualizerLoading> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return CustomPaint(
            painter: _EqualizerBarsPainter(
              progress: _controller.value,
              color: widget.color,
            ),
          );
        },
      ),
    );
  }
}

class _EqualizerBarsPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Random _random = Random(42);

  _EqualizerBarsPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;

    const barCount = 5;
    final barWidth = size.width / (barCount * 2) - 2;
    final maxHeight = size.height;

    for (int i = 0; i < barCount; i++) {
      final phase = (progress + i * 0.2) % 1.0;
      final heightFactor = (sin(phase * pi * 2) + 1) / 2;
      final randomFactor = 0.3 + _random.nextDouble() * 0.7;
      final barHeight = maxHeight * heightFactor * randomFactor;

      final x = i * (barWidth + 4) + barWidth / 2;
      final y1 = (maxHeight - barHeight) / 2;
      final y2 = y1 + barHeight;

      paint.strokeWidth = barWidth;
      canvas.drawLine(Offset(x, y1), Offset(x, y2), paint);
    }
  }

  @override
  bool shouldRepaint(_EqualizerBarsPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
