import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';

// UC-203 · formateadores compartidos de actividad.

void main() {
  group('formatKilometers', () {
    test('convierte metros a km con 2 decimales', () {
      expect(formatKilometers(3400), '3.40 km');
      expect(formatKilometers(0), '0.00 km');
      expect(formatKilometers(null), '0.00 km');
    });
  });

  group('formatDurationLabel', () {
    test('menos de una hora usa min', () {
      expect(
        formatDurationLabel(const Duration(minutes: 25, seconds: 2)),
        '25:02 min',
      );
    });

    test('una hora o más usa h', () {
      expect(
        formatDurationLabel(const Duration(hours: 1, minutes: 5, seconds: 10)),
        '01:05:10 h',
      );
    });
  });

  group('formatPaceLabel', () {
    test('minutos decimales a mm:ss', () {
      expect(formatPaceLabel(12.5), '12:30 /km');
      expect(formatPaceLabel(5.0), '5:00 /km');
    });

    test('los segundos redondeados a 60 acarrean un minuto', () {
      // 5.999 min = 5:59.94 → debe verse 6:00, no 5:60
      expect(formatPaceLabel(5.999), '6:00 /km');
    });

    test('sin dato válido muestra --', () {
      expect(formatPaceLabel(null), '--');
      expect(formatPaceLabel(0), '--');
      expect(formatPaceLabel(double.infinity), '--');
      expect(formatPaceLabel(double.nan), '--');
    });
  });

  group('formatSpeedKmh', () {
    test('convierte m/s a km/h', () {
      expect(formatSpeedKmh(3), '10.8 km/h');
      expect(formatSpeedKmh(0), '0.0 km/h');
    });

    test('sin dato válido muestra --', () {
      expect(formatSpeedKmh(null), '--');
      expect(formatSpeedKmh(double.nan), '--');
    });
  });
}
