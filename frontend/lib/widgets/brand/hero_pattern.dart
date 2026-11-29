import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Dekorasi "gelombang isyarat": cincin konsentris tipis di pojok kanan atas
/// dengan satu cincin amber sebagai aksen.
///
/// Pakai pada `foregroundDecoration` container hero bergradien navy:
///
/// ```dart
/// Container(
///   decoration: BoxDecoration(gradient: ...),
///   foregroundDecoration: const HeroPatternDecoration(radius: 24),
///   child: ...,
/// )
/// ```
///
/// Alpha dibuat sangat rendah agar teks di atasnya tetap terbaca.
class HeroPatternDecoration extends Decoration {
  const HeroPatternDecoration({this.radius = 24});

  /// Radius sudut container induk, supaya pola ikut terpotong membulat.
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _HeroPatternPainter(radius);
}

class _HeroPatternPainter extends BoxPainter {
  _HeroPatternPainter(this.cornerRadius);

  final double cornerRadius;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(offset & size, Radius.circular(cornerRadius)),
    );

    final center = Offset(offset.dx + size.width * 0.94, offset.dy + 8);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.07);

    for (final r in const [70.0, 120.0, 175.0, 235.0, 300.0]) {
      canvas.drawCircle(center, r, ring);
    }

    final accent = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.accentYellow.withValues(alpha: 0.28);
    canvas.drawCircle(center, 95, accent);

    // Titik kecil sebagai "sinyal" pada cincin amber.
    canvas.drawCircle(
      center.translate(-95 * 0.7071, 95 * 0.7071),
      4,
      Paint()..color = AppColors.accentYellow.withValues(alpha: 0.7),
    );

    canvas.restore();
  }
}
