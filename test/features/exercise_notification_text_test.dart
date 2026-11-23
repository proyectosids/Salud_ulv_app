import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';

// UC-203 · texto de la notificación de la actividad en curso, por actividad.

ExerciseNotificationData _data({
  NotificationActivity activity = NotificationActivity.walk,
  double meters = 3400,
  int seconds = 1502,
  int? steps = 4210,
  double? speed,
  double? calories = 210.4,
  double? cadence = 112.3,
}) => ExerciseNotificationData(
  activity: activity,
  distanceMeters: meters,
  elapsedSeconds: seconds,
  steps: steps,
  currentSpeedMetersPerSecond: speed,
  caloriesBurned: calories,
  cadence: cadence,
);

void main() {
  group('título (igual para todas las actividades)', () {
    test('tipo, distancia y tiempo', () {
      expect(_data().title, 'Caminata · 3.40 km · 25:02');
      expect(
        _data(activity: NotificationActivity.running).title,
        'Running · 3.40 km · 25:02',
      );
      expect(
        _data(activity: NotificationActivity.cycling).title,
        'Ciclismo · 3.40 km · 25:02',
      );
    });

    test('el tiempo pasa a h:mm:ss después de una hora', () {
      expect(_data(seconds: 3910).timeLabel, '1:05:10');
      expect(_data(seconds: 59).timeLabel, '00:59');
    });
  });

  group('caminata: pasos, ritmo, calorías y cadencia', () {
    test('texto completo', () {
      // 1502 s / 3.4 km = 7:22 /km
      expect(
        _data().content(isTracking: true),
        '4210 pasos · 7:22 /km · 210 kcal · 112 pasos/min',
      );
    });

    test('sin contador de pasos omite los pasos', () {
      expect(
        _data(steps: null).content(isTracking: true),
        '7:22 /km · 210 kcal · 112 pasos/min',
      );
    });

    test('sin cadencia confiable (primeros segundos) la omite', () {
      expect(
        _data(cadence: null).content(isTracking: true),
        '4210 pasos · 7:22 /km · 210 kcal',
      );
    });
  });

  group('running: ritmo promedio, ritmo actual, calorías y cadencia', () {
    test('texto completo', () {
      // 3 m/s = 5:33 /km
      final text = _data(
        activity: NotificationActivity.running,
        steps: null,
        speed: 3,
      ).content(isTracking: true);
      expect(
        text,
        'Prom 7:22 /km · Actual 5:33 /km · 210 kcal · 112 pasos/min',
      );
    });

    test('detenido no calcula ritmo actual', () {
      final text = _data(
        activity: NotificationActivity.running,
        speed: 0.1,
      ).content(isTracking: true);
      expect(text, contains('Actual --'));
    });

    test('sin velocidad conocida no calcula ritmo actual', () {
      final text = _data(
        activity: NotificationActivity.running,
      ).content(isTracking: true);
      expect(text, contains('Actual --'));
    });
  });

  group('ciclismo: velocidad actual, promedio y calorías (sin cadencia)', () {
    test('texto completo', () {
      // 3400 m / 1502 s = 8.1 km/h ; actual 5 m/s = 18.0 km/h
      final text = _data(
        activity: NotificationActivity.cycling,
        steps: null,
        speed: 5,
        cadence: null,
      ).content(isTracking: true);
      expect(text, '18.0 km/h · Prom 8.1 km/h · 210 kcal');
      expect(text, isNot(contains('/km')));
      expect(text, isNot(contains('pasos')));
    });

    test('aunque llegara una cadencia, ciclismo no la muestra', () {
      final text = _data(
        activity: NotificationActivity.cycling,
        speed: 5,
      ).content(isTracking: true);
      expect(text, isNot(contains('pasos/min')));
    });

    test('sin velocidad actual muestra --', () {
      final text = _data(
        activity: NotificationActivity.cycling,
      ).content(isTracking: true);
      expect(text, startsWith('-- · Prom'));
    });
  });

  group('calorías', () {
    test('se redondean a entero', () {
      expect(_data(calories: 209.6).caloriesLabel, '210 kcal');
      expect(_data(calories: 0).caloriesLabel, '0 kcal');
    });

    test('sin dato o inválidas se omiten', () {
      expect(_data(calories: null).caloriesLabel, isNull);
      expect(_data(calories: double.nan).caloriesLabel, isNull);
      expect(_data(calories: -5).caloriesLabel, isNull);
    });
  });

  test('cadencia cero o inválida se omite', () {
    expect(_data(cadence: 0).cadenceLabel, isNull);
    expect(_data(cadence: double.infinity).cadenceLabel, isNull);
  });

  test('en pausa lo indica en cualquier actividad', () {
    for (final activity in NotificationActivity.values) {
      expect(
        _data(activity: activity).content(isTracking: false),
        startsWith('En pausa'),
      );
    }
  });

  group('promedios', () {
    test('con muy poca distancia no se calculan (evita valores absurdos)', () {
      expect(_data(meters: 20, seconds: 30).averagePaceLabel, '--');
      expect(_data(meters: 20, seconds: 30).averageSpeedLabel, '--');
      expect(_data(meters: 0, seconds: 30).averagePaceLabel, '--');
    });

    test('sin tiempo no se calculan', () {
      expect(_data(seconds: 0).averagePaceLabel, '--');
    });

    test('los segundos que redondean a 60 acarrean un minuto', () {
      expect(_data(meters: 1000, seconds: 359).averagePaceLabel, '5:59 /km');
      expect(
        _data(meters: 100000, seconds: 35999).averagePaceLabel,
        '6:00 /km',
      );
    });
  });

  group('viaje entre isolates', () {
    test('toMap / fromMap conservan los datos', () {
      final original = _data(
        activity: NotificationActivity.running,
        steps: null,
        speed: 3,
      );
      final copy = ExerciseNotificationData.fromMap(original.toMap());
      expect(copy.activity, NotificationActivity.running);
      expect(copy.title, original.title);
      expect(
        copy.content(isTracking: true),
        original.content(isTracking: true),
      );
      expect(copy.steps, isNull);
      expect(copy.caloriesBurned, original.caloriesBurned);
      expect(copy.cadence, original.cadence);
    });

    test('tolera enteros donde se esperaban decimales', () {
      final copy = ExerciseNotificationData.fromMap({
        'activity': 'cycling',
        'distanceMeters': 1000, // int
        'elapsedSeconds': 300.0, // double
        'currentSpeed': 4, // int
        'caloriesBurned': 150, // int
        'cadence': 100, // int
      });
      expect(copy.distanceMeters, 1000.0);
      expect(copy.elapsedSeconds, 300);
      expect(copy.currentSpeedMetersPerSecond, 4.0);
      expect(copy.caloriesBurned, 150.0);
      expect(copy.cadence, 100.0);
    });

    test('un mensaje incompleto no lanza excepción', () {
      final copy = ExerciseNotificationData.fromMap({});
      expect(copy.title, 'Caminata · 0.00 km · 00:00');
    });
  });
}
