import 'package:flutter/material.dart';
import 'package:flutter_confetti/flutter_confetti.dart';

/// Helper selebrasi konfeti ringan berbasis `flutter_confetti` untuk momen
/// keberhasilan latihan target, penyelesaian quest, atau kenaikan level.
abstract final class ConfettiHelper {
  /// Menjalankan ledakan konfeti singkat pada overlay aktif bila context siap.
  static void celebrate(BuildContext context, {bool big = false}) {
    if (!context.mounted) return;
    if (Overlay.maybeOf(context) == null) return;
    try {
      Confetti.launch(
        context,
        options: ConfettiOptions(
          particleCount: big ? 90 : 55,
          spread: big ? 75 : 60,
          y: 0.62,
        ),
      );
    } catch (_) {
      // Abaikan bila overlay tidak tersedia pada lingkungan pengujian minimal.
    }
  }
}
