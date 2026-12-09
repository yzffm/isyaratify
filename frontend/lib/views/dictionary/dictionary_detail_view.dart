import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/dictionary_controller.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/letter_model.dart';
import '../../widgets/brand/hero_pattern.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/state_views.dart';
import 'dictionary_widgets.dart';

/// Halaman detail satu huruf BISINDO (`/dictionary/:letter`).
///
/// Dibuka saat kartu huruf di Kamus diklik, sehingga detail gestur tampil
/// penuh di halaman sendiri, bukan di panel samping.
class DictionaryDetailView extends StatefulWidget {
  const DictionaryDetailView({super.key, required this.letterCode});

  /// Kode huruf dari URL, mis. `A` (tidak peka huruf besar/kecil).
  final String letterCode;

  @override
  State<DictionaryDetailView> createState() => _DictionaryDetailViewState();
}

class _DictionaryDetailViewState extends State<DictionaryDetailView> {
  @override
  void initState() {
    super.initState();
    // Saat halaman dibuka langsung lewat URL, data penguasaan belum dimuat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final dictionary = context.read<DictionaryController>();
      if (!dictionary.isLoading &&
          (dictionary.masteryByLetter.isEmpty ||
              dictionary.signMedia.isEmpty)) {
        dictionary.loadDictionary();
      }
    });
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.dictionary);
    }
  }

  void _openNeighbor(LetterModel letter) {
    // Mengganti halaman ini agar tombol kembali tetap sekali tekan ke Kamus.
    context.pushReplacement(AppRoutes.dictionaryLetter(letter.letter));
  }

  @override
  Widget build(BuildContext context) {
    final dictionary = context.watch<DictionaryController>();
    final ext = IsyaratifyColors.of(context);
    final layout = AppBreakpoints.of(context);
    final isCompact = layout == AppLayoutSize.compact;

    final code = widget.letterCode.trim().toUpperCase();
    final letters = dictionary.allLetters;
    final index = letters.indexWhere((item) => item.letter == code);
    final letter = index >= 0 ? letters[index] : null;

    return ColoredBox(
      color: ext.surfaceCanvas,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isCompact ? 16 : 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Kembali ke Kamus'),
                  ),
                ),
                const SizedBox(height: 8),
                if (letter == null)
                  AppEmptyState(
                    title: 'Huruf Tidak Ditemukan',
                    description:
                        'Huruf "${widget.letterCode}" tidak ada di kamus A–Z.',
                    icon: Icons.search_off_rounded,
                    actionLabel: 'Lihat Semua Huruf',
                    onAction: () => context.go(AppRoutes.dictionary),
                  )
                else ...[
                  _LetterHero(
                    letter: letter,
                    position: index + 1,
                    total: letters.length,
                    previous: index > 0 ? letters[index - 1] : null,
                    next: index < letters.length - 1
                        ? letters[index + 1]
                        : null,
                    onOpenNeighbor: _openNeighbor,
                    isCompact: isCompact,
                  ),
                  const SizedBox(height: 20),
                  AppCard(
                    padding: EdgeInsets.all(isCompact ? 18 : 24),
                    child: DictionaryInspectorPanel(
                      letter: letter,
                      mastery: dictionary.masteryFor(letter.letter),
                      isInSheet: true,
                      signMedia: dictionary.signMediaFor(letter.letter),
                      signStatus: dictionary.signStatus,
                      signError: dictionary.signError,
                      onRetrySign: dictionary.retrySignMedia,
                      onStartPractice: () => context.push(
                        AppRoutes.practiceWithTarget(letter.letter),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LetterHero extends StatelessWidget {
  const _LetterHero({
    required this.letter,
    required this.position,
    required this.total,
    required this.previous,
    required this.next,
    required this.onOpenNeighbor,
    required this.isCompact,
  });

  final LetterModel letter;
  final int position;
  final int total;
  final LetterModel? previous;
  final LetterModel? next;
  final ValueChanged<LetterModel> onOpenNeighbor;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final neighborButtons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: previous == null ? null : () => onOpenNeighbor(previous!),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.35),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
          ),
          icon: const Icon(Icons.chevron_left_rounded, size: 18),
          label: Text(previous == null ? 'Sebelumnya' : previous!.letter),
        ),
        OutlinedButton.icon(
          onPressed: next == null ? null : () => onOpenNeighbor(next!),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.35),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
          ),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.chevron_right_rounded, size: 18),
          label: Text(next == null ? 'Berikutnya' : next!.letter),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(isCompact ? 20 : 28),
      foregroundDecoration: const HeroPatternDecoration(radius: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.midnight,
            AppColors.headerIndigo,
            AppColors.primary,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.midnight.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _SignalLetterBox(
            letter: letter.letter,
            size: isCompact ? 84 : 108,
            fontSize: isCompact ? 48 : 64,
          ),
          SizedBox(width: isCompact ? 16 : 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Huruf ke-$position dari $total',
                  style: AppTextStyles.headlineMd.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  letter.handCount == 1
                      ? 'Dibentuk dengan 1 tangan'
                      : 'Dibentuk dengan 2 tangan',
                  style: AppTextStyles.bodyMd.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 14),
                neighborButtons,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kotak huruf besar di hero: muncul membal sekali, diikuti satu gelombang
/// amber yang menyebar dan memudar (tidak berulang agar tidak mengganggu).
class _SignalLetterBox extends StatelessWidget {
  const _SignalLetterBox({
    required this.letter,
    required this.size,
    required this.fontSize,
  });

  final String letter;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final ext = IsyaratifyColors.of(context);

    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: ext.accentYellow, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: AppTextStyles.displayLetter.copyWith(
          fontSize: fontSize,
          height: 1,
          color: Colors.white,
        ),
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) return box;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IgnorePointer(
          child:
              Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: ext.accentYellow.withValues(alpha: 0.85),
                        width: 2,
                      ),
                    ),
                  )
                  .animate(delay: 250.ms)
                  .scale(
                    begin: const Offset(1, 1),
                    end: const Offset(1.55, 1.55),
                    duration: 900.ms,
                    curve: Curves.easeOut,
                  )
                  .fadeOut(duration: 900.ms, curve: Curves.easeOut),
        ),
        box
            .animate()
            .scale(
              begin: const Offset(0.7, 0.7),
              end: const Offset(1, 1),
              duration: 480.ms,
              curve: Curves.easeOutBack,
            )
            .fadeIn(duration: 240.ms),
      ],
    );
  }
}
