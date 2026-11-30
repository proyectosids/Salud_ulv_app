import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/models/streak.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_streak.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/streak_widgets.dart';

// UC-209: cálculo de la racha y sus tarjetas.

Walk _walk(DateTime date) => Walk(
  activityID: '${date.microsecondsSinceEpoch}',
  userUUID: 'u',
  duration: const Duration(minutes: 30),
  caloriesBurned: 100,
  registeredAt: date,
  distance: 2000,
  avgPace: 12,
  elevationGain: 0,
  avgCadence: 100,
  steps: 2500,
  avgSteps: 90,
);

/// Sábado 28 de noviembre de 2026.
final _now = DateTime(2026, 11, 28, 20);

DateTime _nov(int day, [int hour = 7]) => DateTime(2026, 11, day, hour);

StreakSummary _streak(List<int> days) =>
    buildStreak([for (final d in days) _walk(_nov(d))], _now);

void main() {
  test('sin actividades no hay racha ni días fallados', () {
    final s = _streak([]);

    expect(s.hasHistory, isFalse);
    expect(s.current, 0);
    expect(s.best, 0);
    expect(s.week.map((d) => d.status), [
      ...List.filled(5, StreakDayStatus.none),
      StreakDayStatus.pending,
      StreakDayStatus.future,
    ]);
  });

  test('cuenta los días seguidos hasta hoy, sin repetir el mismo día', () {
    final s = _streak([26, 27, 28, 28]);

    expect(s.current, 3);
    expect(s.activeToday, isTrue);
    expect(s.weekActiveDays, 3);
    expect(s.weekDistanceMeters, 8000);
    expect(s.weekDuration, const Duration(minutes: 120));
  });

  test('hoy sin actividad todavía no rompe la racha', () {
    final s = _streak([25, 26, 27]);

    expect(s.current, 3);
    expect(s.activeToday, isFalse);
  });

  test('un día sin actividad la reinicia y se conserva la mejor', () {
    final s = _streak([2, 3, 4, 5, 23, 25]);

    expect(s.current, 0);
    expect(s.best, 4);
    // Lunes 23 activo, martes 24 fallado.
    expect(s.week[0].status, StreakDayStatus.active);
    expect(s.week[1].status, StreakDayStatus.missed);
  });

  test('sigue de un mes a otro y no suma la semana anterior', () {
    final s = buildStreak(
      [
        _walk(DateTime(2026, 10, 31, 23, 59)),
        _walk(DateTime(2026, 11, 1, 0, 1)),
      ],
      DateTime(2026, 11, 2, 9),
    );

    expect(s.current, 2);
    expect(s.weekDistanceMeters, 0);
  });

  for (final days in [
    <int>[],
    [2, 3],
    [23, 24, 26, 27, 28],
  ]) {
    testWidgets('las tarjetas caben en teléfono chico ($days)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(300, 900);
      addTearDown(tester.view.reset);
      final summary = _streak(days);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: const [
              AppColors.light,
              AppSpacing.standard,
              AppFonts.standard,
              AppShadows.standard,
            ],
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  StreakWeekCard(summary: summary),
                  StreakProgressCard(summary: summary),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        find.text('Comenzar actividad'),
        summary.current == 0 ? findsOneWidget : findsNothing,
      );
    });
  }
}
