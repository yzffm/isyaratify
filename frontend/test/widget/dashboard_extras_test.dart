import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratify/core/theme/app_theme.dart';
import 'package:isyaratify/models/attempt_model.dart';
import 'package:isyaratify/views/home/dashboard_extras.dart';

PracticeAttemptModel _attempt(String id, DateTime at) {
  return PracticeAttemptModel(
    id: id,
    userId: 'u1',
    predictedLetter: 'A',
    confidence: 0.9,
    isCorrect: true,
    createdAt: at,
  );
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('DashboardWeeklyStreakCard menandai hari yang punya latihan', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 25, 10);
    await tester.pumpWidget(
      _host(
        DashboardWeeklyStreakCard(
          now: now,
          currentStreak: 3,
          recentAttempts: [
            _attempt('1', DateTime(2026, 11, 25, 9)),
            _attempt('2', DateTime(2026, 11, 25, 8)),
            _attempt('3', DateTime(2026, 11, 23, 20)),
            // Di luar jendela 7 hari: tidak boleh dihitung.
            _attempt('4', DateTime(2026, 11, 10, 9)),
          ],
        ),
      ),
    );

    expect(find.text('Minggu Ini'), findsOneWidget);
    expect(find.text('2/7 hari'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(find.textContaining('3 hari berturut-turut'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DashboardWeeklyStreakCard aman saat belum ada latihan', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        DashboardWeeklyStreakCard(
          now: DateTime(2026, 11, 25),
          currentStreak: 0,
          recentAttempts: const [],
        ),
      ),
    );

    expect(find.text('0/7 hari'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.textContaining('Belum ada streak'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('DashboardDidYouKnowCard.indexFor berputar per hari dalam setahun', () {
    expect(DashboardDidYouKnowCard.indexFor(DateTime(2026, 1, 1)), 0);
    expect(DashboardDidYouKnowCard.indexFor(DateTime(2026, 1, 2)), 1);
    expect(
      DashboardDidYouKnowCard.indexFor(DateTime(2026, 1, 5)),
      DashboardDidYouKnowCard.indexFor(DateTime(2026, 1, 1)),
    );
  });

  testWidgets('DashboardDidYouKnowCard menampilkan fakta sesuai tanggal', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(DashboardDidYouKnowCard(now: DateTime(2026, 1, 2))),
    );

    expect(find.text('Tahukah kamu?'), findsOneWidget);
    expect(find.text(DashboardDidYouKnowCard.facts[1]), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
