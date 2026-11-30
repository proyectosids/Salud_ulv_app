import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_progress_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';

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

  test('el año suma por mes, en pasos o en distancia', () {
    final progress = GroupProgress(
      week: _progress.week,
      month: _progress.month,
      year: ActivityWeek(start: DateTime(2026, 1, 1), end: DateTime(2026, 12, 31)),
      types: _progress.types,
      monthlySeries: {
        ActivityGroupType.walk: [
          ProgressDay(date: DateTime(2026, 3), steps: 50, distanceMeters: 1),
          ProgressDay(date: DateTime(2026, 11), steps: 70, distanceMeters: 1),
        ],
      },
    );
    final year = progressBars(progress, ActivityGroupType.walk, ProgressPeriod.year);
    expect(year.length, 12);
    expect(year[2].value, 50);
    expect(year[10].value, 70);
    final meters = progressBars(progress, ActivityGroupType.walk, ProgressPeriod.year, distance: true);
    expect(meters[2].value, 1);
  });

  test('al podio solo suben quienes tienen actividad', () {
    List<String?> podium(ActivityGroupType type) => [
      for (final entry in podiumOf(rankMembers(_members, type, ProgressPeriod.week)))
        entry.member.firstname,
    ];
    expect(podium(ActivityGroupType.walk), ['Beto', 'Ana']);
    expect(podium(ActivityGroupType.cycling), isEmpty);
  });

  testWidgets('la lista empieza en el 4.º, recorta, deja ver mi fila y se abre', (tester) async {
    final members = [
      for (var i = 1; i <= 12; i++)
        _member('P$i', isMe: i == 11, steps: 1300 - i * 100),
    ];
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: GroupRoster(title: 'Mi grupo', progress: _progress, members: members),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Podio (P1 a P3), cinco más (P4 a P8) y la propia (P11).
    expect(find.text('P4'), findsOneWidget);
    expect(find.text('P8'), findsOneWidget);
    expect(find.text('P9'), findsNothing);
    expect(find.text('P11 (tú)'), findsOneWidget);

    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();
    expect(find.text('P9'), findsOneWidget);
    expect(find.text('P12'), findsOneWidget);
    await tester.tap(find.text('Ver menos'));
    await tester.pumpAndSettle();
    expect(find.text('P9'), findsNothing);
    expect(tester.takeException(), isNull);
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
    // Sin año en los datos no se ofrece.
    expect(find.text('Año'), findsNothing);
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
    // Podio: Beto y Ana tienen pasos; Carla no, y queda en la lista sin lugar.
    expect(find.text('Ana (tú)'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Carla'), findsOneWidget);
    expect(find.text('Sin registros'), findsOneWidget);

    // Gráfica como la de Progreso: barras al inicio, líneas y pasos o distancia.
    expect(find.byType(CustomDataChart), findsOneWidget);
    expect(tester.widget<CustomDataChart>(find.byType(CustomDataChart)).type, ChartType.bar);
    // Con 12,000 pasos el eje va en miles, para que los números no se partan.
    expect(find.text('Total del grupo por día, en miles de pasos'), findsOneWidget);
    expect(
      tester.widget<CustomDataChart>(find.byType(CustomDataChart)).values,
      [0, 12, 0, 0, 0, 0, 0],
    );
    await tester.ensureVisible(find.text('Líneas'));
    await tester.tap(find.text('Líneas'));
    await tester.pumpAndSettle();
    expect(tester.widget<CustomDataChart>(find.byType(CustomDataChart)).type, ChartType.line);
    await tester.ensureVisible(find.widgetWithText(MetricChip, 'Distancia'));
    await tester.tap(find.widgetWithText(MetricChip, 'Distancia'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CustomDataChart>(find.byType(CustomDataChart)).values,
      [0, 14, 0, 0, 0, 0, 0],
    );

    await tester.ensureVisible(find.text('Mes'));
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
