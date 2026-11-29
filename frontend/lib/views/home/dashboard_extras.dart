import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/attempt_model.dart';
import '../../widgets/common/app_card.dart';

const List<String> _kDayLabels = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

/// Kartu 7 hari terakhir: hari mana saja pengguna sudah berlatih.
///
/// Data berasal dari [recentAttempts] (percobaan latihan terbaru), sehingga
/// hanya menandai hari yang benar-benar punya catatan latihan.
class DashboardWeeklyStreakCard extends StatelessWidget {
  const DashboardWeeklyStreakCard({
    super.key,
    required this.recentAttempts,
    required this.currentStreak,
    this.now,
  });

  final List<PracticeAttemptModel> recentAttempts;
  final int currentStreak;

  /// Dapat disuntikkan pada test; default memakai waktu saat ini.
  final DateTime? now;

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final ext = IsyaratifyColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final today = _dayOnly(now ?? DateTime.now());

    final practicedDays = <DateTime>{
      for (final attempt in recentAttempts)
        _dayOnly(attempt.createdAt.toLocal()),
    };

    // Konstruktor DateTime menormalkan hari negatif, aman terhadap DST.
    final days = List<DateTime>.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day - (6 - i)),
    );
    final practicedCount = days.where(practicedDays.contains).length;

    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: ext.accentYellowLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  size: 18,
                  color: scheme.secondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Minggu Ini',
                  style: AppTextStyles.headlineSm.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
              Text(
                '$practicedCount/7 hari',
                style: AppTextStyles.labelMd.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final day in days)
                _DayDot(
                  label: _kDayLabels[day.weekday - 1],
                  practiced: practicedDays.contains(day),
                  isToday: day == today,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            currentStreak > 0
                ? '$currentStreak hari berturut-turut. Latihan hari ini '
                      'menjaga streak-mu tetap menyala.'
                : 'Belum ada streak. Satu latihan singkat hari ini sudah '
                      'cukup untuk memulai.',
            style: AppTextStyles.bodySm.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.label,
    required this.practiced,
    required this.isToday,
  });

  final String label;
  final bool practiced;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final ext = IsyaratifyColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    final fill = practiced ? scheme.primary : scheme.surfaceContainerHigh;

    return Semantics(
      label:
          '$label: ${practiced ? 'sudah berlatih' : 'belum berlatih'}'
          '${isToday ? ', hari ini' : ''}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: isToday
                  ? Border.all(color: ext.accentYellow, width: 2.5)
                  : null,
            ),
            child: practiced
                ? Icon(Icons.check_rounded, size: 18, color: scheme.onPrimary)
                : null,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppTextStyles.labelSm.copyWith(
              color: isToday ? scheme.onSurface : scheme.onSurfaceVariant,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fakta singkat yang berganti setiap hari, mengisi ruang kosong di Dashboard.
class DashboardDidYouKnowCard extends StatelessWidget {
  const DashboardDidYouKnowCard({super.key, this.now});

  /// Dapat disuntikkan pada test; default memakai waktu saat ini.
  final DateTime? now;

  static const List<String> facts = [
    'BISINDO tumbuh secara alami di komunitas Tuli Indonesia, dan banyak '
        'hurufnya dibentuk dengan dua tangan.',
    'Isyaratify mengenali 26 huruf statis A–Z. Gerakan dinamis dan kalimat '
        'belum didukung.',
    'Pelacakan tangan membaca 21 titik sendi pada setiap tangan, dan dihitung '
        'langsung di perangkatmu.',
    'Latihan singkat setiap hari biasanya lebih membantu mengingat daripada '
        'satu sesi panjang yang jarang.',
  ];

  /// Indeks fakta untuk tanggal tertentu (stabil sepanjang hari).
  static int indexFor(DateTime date) {
    final startOfYear = DateTime(date.year);
    final dayOfYear = DateTime(
      date.year,
      date.month,
      date.day,
    ).difference(startOfYear).inDays;
    return dayOfYear % facts.length;
  }

  @override
  Widget build(BuildContext context) {
    final fact = facts[indexFor(now ?? DateTime.now())];

    return Container(
      padding: const EdgeInsets.all(24),
      foregroundDecoration: const _FactAccent(),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.midnight, AppColors.headerIndigo],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: AppColors.accentYellow,
              ),
              const SizedBox(width: 8),
              Text(
                'Tahukah kamu?',
                style: AppTextStyles.labelLg.copyWith(
                  color: AppColors.accentYellow,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            fact,
            style: AppTextStyles.bodyLg.copyWith(
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Garis aksen amber tipis di tepi kiri kartu fakta.
class _FactAccent extends Decoration {
  const _FactAccent();

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _FactAccentPainter();
}

class _FactAccentPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    final rect = Rect.fromLTWH(offset.dx, offset.dy + 24, 4, size.height - 48);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      Paint()..color = AppColors.accentYellow,
    );
  }
}
