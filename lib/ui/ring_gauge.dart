import 'dart:math';

import 'package:keepbest/ui/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Vòng dung lượng giống icon app, [child] nằm ở giữa.
///
/// Mỗi phần trong [segments] chiếm một đoạn theo tỷ lệ với [total]; phần còn
/// thiếu hiện màu nền của vòng.
class RingGauge extends StatelessWidget {
  const RingGauge({
    super.key,
    required this.segments,
    required this.total,
    required this.child,
  });

  final List<({num value, Color color})> segments;
  final num total;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 196,
      child: CustomPaint(
        painter: _RingPainter(segments, total),
        child: Padding(
          padding: const EdgeInsets.all(38),
          // Chữ to theo cài đặt máy thì thu lại cho vừa lòng vòng.
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.segments, this.total);

  static const _stroke = 16.0;
  static const _gap = 0.06;

  final List<({num value, Color color})> segments;
  final num total;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = AppColors.card);
    if (total <= 0) return;

    final visible = segments.where((segment) => segment.value > 0).toList();
    final gap = visible.length > 1 ? _gap : 0.0;
    var start = -pi / 2;
    for (final segment in visible) {
      final sweep = 2 * pi * segment.value / total;
      canvas.drawArc(
        rect,
        start + gap / 2,
        max(sweep - gap, 0.02),
        false,
        paint..color = segment.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => true;
}
