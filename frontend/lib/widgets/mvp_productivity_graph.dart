import 'package:flutter/material.dart';

import '../models/igris_mvp_stats.dart';
import '../theme/app_theme.dart';

class MvpProductivityGraph extends StatelessWidget {
  const MvpProductivityGraph({
    super.key,
    required this.points,
  });

  final List<MvpTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxWidth < 600 ? 220.0 : 260.0;
        return SizedBox(
          height: height,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Last 7 days',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: CustomPaint(
                  painter: _GraphPainter(points),
                  child: Container(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: points
                    .map(
                      (point) => Expanded(
                        child: Text(
                          point.label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GraphPainter extends CustomPainter {
  const _GraphPainter(this.points);

  final List<MvpTrendPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppTheme.line
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) {
      return;
    }

    final stepX =
        points.length == 1 ? size.width : size.width / (points.length - 1);
    final path = Path();
    final fillPath = Path();
    for (var i = 0; i < points.length; i++) {
      final x = stepX * i;
      final y = size.height - (points[i].value.clamp(0.0, 1.0) * size.height);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath
      ..lineTo(size.width, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x559B5CFF),
          Color(0x106FA8FF),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..shader = const LinearGradient(
        colors: [AppTheme.electricViolet, AppTheme.softBlue],
      ).createShader(Offset.zero & size)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()..color = AppTheme.electricViolet;
    for (var i = 0; i < points.length; i++) {
      final x = stepX * i;
      final y = size.height - (points[i].value.clamp(0.0, 1.0) * size.height);
      canvas.drawCircle(Offset(x, y), 4.5, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
