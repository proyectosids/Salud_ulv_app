import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_progress_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_widgets.dart';

// UC-402: ranking, sumatoria, aporte y gráficas del grupo.

GroupParticipant _member(String name, {bool isMe = false, int? steps, double km = 0, double? runKm}) =>
    GroupParticipant(
      firstname: name,
      isMe: isMe,
      totals: {
        if (steps != null)
          ActivityGroupType.walk: PeriodTotals(
            week: MemberActivity(steps: steps, distanceMeters: km * 1000),
            month: MemberActivity(steps: steps * 3, distanceMeters: km * 3000),
          ),
        if (runKm != null)
          ActivityGroupType.running: PeriodTotals(week: MemberActivity(distanceMeters: runKm * 1000)),
      },
    );

final _members = [
  _member('Ana', isMe: true, steps: 3000, km: 9),
  _member('Beto', steps: 9000, km: 5, runKm: 2),
  _member('Carla', runKm: 8),
];

final _progress = GroupProgress(
  week: ActivityWeek(start: DateTime(2026, 11, 23), end: DateTime(2026, 11, 29)),
  month: ActivityWeek(start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 30)),
  types: const [ActivityGroupType.walk, ActivityGroupType.running, ActivityGroupType.cycling],
  effort: const {
    ActivityGroupType.walk: PeriodEffort(
      week: EffortSummary(
        group: Effort(duration: Duration(minutes: 90), calories: 640),
        mine: Effort(duration: Duration(minutes: 25), calories: 150),
      ),
    ),
  },
  series: {
    ActivityGroupType.walk: [
      ProgressDay(date: DateTime(2026, 11, 2), steps: 100, distanceMeters: 1),
      ProgressDay(date: DateTime(2026, 11, 24), steps: 12000, distanceMeters: 14000),
    ],
  },
);

List<String?> _names(ActivityGroupType type) => [
  for (final entry in rankMembers(_members, type, ProgressPeriod.week)) entry.member.firstname,
];

void main() {
  test('caminata ordena por pasos y running por kilómetros; sin registros al final', () {
    expect(_names(ActivityGroupType.walk), ['Beto', 'Ana', 'Carla']);
    expect(_names(ActivityGroupType.running), ['Carla', 'Beto', 'Ana']);
    expect(_names(ActivityGroupType.cycling), ['Ana', 'Beto', 'Carla']);
  });

  test('total del grupo y aporte propio, por semana y por mes', () {
    expect(groupTotal(_members, ActivityGroupType.walk, ProgressPeriod.week), 12000);
    expect(myTotal(_members, ActivityGroupType.walk, ProgressPeriod.week), 3000);
    expect(groupTotal(_members, ActivityGroupType.walk, ProgressPeriod.month), 36000);
  });

  test('barras: un día cada una en la semana y bloques de 7 días en el mes', () {
    final week = progressBars(_progress, ActivityGroupType.walk, ProgressPeriod.week);
    expect(week.map((bar) => bar.value), [0, 12000, 0, 0, 0, 0, 0]);
    final month = progressBars(_progress, ActivityGroupType.walk, ProgressPeriod.month);
    expect(month.map((bar) => bar.value), [100, 0, 0, 12000, 0]);
  });

  test('porcentaje en texto: sin redondear a 0% o 100% lo que no lo es', () {
    expect(contributionLabel(0, 100), '0%');
    expect(contributionLabel(1, 1000), '<1%');
    expect(contributionLabel(999, 1000), '>99%');
    expect(contributionLabel(100, 100), '100%');
    expect(contributionLabel(0, 0), '0%');
  });

  testWidgets('selector de actividad y periodo en un teléfono angosto', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: GroupRoster(title: 'Mi grupo', progress: _progress, members: _members),
          ),
        ),
      ),
    );
    // La dona se llena con animación; el porcentaje se lee desde el principio.
    expect(find.text('25%'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    // Sumatorias del grupo (cifra) y propias (etiqueta).
    expect(find.text('Pasos · tú 3,000'), findsOneWidget);
    expect(find.text('12,000'), findsOneWidget);
    expect(find.text('Distancia · tú 9.00 km'), findsOneWidget);
    expect(find.text('14.00 km'), findsOneWidget);
    expect(find.text('Tiempo · tú 25:00 min'), findsOneWidget);
    expect(find.text('01:30:00 h'), findsOneWidget);
    expect(find.text('Calorías · tú 150 kcal'), findsOneWidget);
    expect(find.text('640 kcal'), findsOneWidget);
    expect(find.text('Tu aporte: 3,000 pasos'), findsOneWidget);
    expect(find.text('Resto del grupo: 9,000 pasos'), findsOneWidget);
    expect(find.text('Ana (tú)'), findsOneWidget);

    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();
    expect(find.text('36,000'), findsOneWidget);

    await tester.ensureVisible(find.text('Ciclismo'));
    await tester.tap(find.text('Ciclismo'));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no hay actividad en este periodo.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
