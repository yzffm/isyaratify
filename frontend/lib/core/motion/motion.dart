import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_colors.dart';

/// Memberi efek gerak pada kartu/tombol yang bisa diklik:
/// terangkat sedikit (dengan bayangan navy) saat disorot mouse, dan
/// mengecil tipis saat ditekan.
///
/// Memakai [Listener] dan [MouseRegion] yang bersifat pasif, sehingga tidak
/// mengganggu `onTap`/`InkWell` milik [child]. Otomatis nonaktif bila
/// [enabled] bernilai `false` atau pengguna meminta animasi dikurangi.
class HoverPressMotion extends StatefulWidget {
  const HoverPressMotion({
    super.key,
    required this.child,
    this.enabled = true,
    this.hoverLift = 3,
    this.pressScale = 0.97,
    this.borderRadius,
  });

  final Widget child;
  final bool enabled;

  /// Jarak angkat (piksel) saat hover.
  final double hoverLift;

  /// Skala saat ditekan (1.0 = tanpa perubahan).
  final double pressScale;

  /// Radius sudut untuk bayangan hover. Bila `null`, tanpa bayangan.
  final BorderRadius? borderRadius;

  @override
  State<HoverPressMotion> createState() => _HoverPressMotionState();
}

class _HoverPressMotionState extends State<HoverPressMotion> {
  bool _hovering = false;
  bool _pressed = false;

  void _setHover(bool value) {
    if (_hovering == value) return;
    setState(() => _hovering = value);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    final lifted = _hovering && !_pressed;
    final radius = widget.borderRadius;

    return MouseRegion(
      onEnter: (_) => _setHover(true),
      onExit: (_) => _setHover(false),
      child: Listener(
        onPointerDown: (_) => _setPressed(true),
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(
            0,
            lifted ? -widget.hoverLift : 0,
            0,
          ),
          decoration: radius == null
              ? null
              : BoxDecoration(
                  borderRadius: radius,
                  boxShadow: lifted
                      ? [
                          BoxShadow(
                            color: AppColors.midnight.withValues(alpha: 0.16),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ]
                      : const [],
                ),
          child: AnimatedScale(
            scale: _pressed ? widget.pressScale : 1,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Animasi masuk singkat: memudar sambil membesar halus.
extension EntranceMotion on Widget {
  /// Dipakai sekali saat widget pertama tampil. Gunakan [delay] berbeda untuk
  /// membuat kemunculan bergantian (stagger). Dilewati bila pengguna meminta
  /// animasi dikurangi.
  Widget entrance(BuildContext context, {Duration delay = Duration.zero}) {
    if (MediaQuery.disableAnimationsOf(context)) return this;
    return animate(delay: delay)
        .fadeIn(duration: 280.ms, curve: Curves.easeOut)
        .scale(
          begin: const Offset(0.94, 0.94),
          end: const Offset(1, 1),
          duration: 320.ms,
          curve: Curves.easeOutCubic,
        );
  }
}
