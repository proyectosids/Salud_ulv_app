import 'package:salud_ulv_app/src/core/models/exercise_summaries.dart';

String formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}

String formatDuration(Duration d) {
  final hours = d.inHours;
  final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');

  return hours > 0
      ? '${hours.toString().padLeft(2, '0')}:$minutes:$seconds'
      : '$minutes:$seconds';
}

String formatDateWithWord(DateTime d) {
  const months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  return '${d.day} ${months[d.month - 1]} ${d.year}';
}


String formatTime(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final period = d.hour >= 12 ? 'PM' : 'AM';

  return '$hour:$minute $period';
}



String formatDurationFromSeconds(double? seconds) {
  if (seconds == null) return '-';

  final duration = Duration(seconds: seconds.round());
  final h = duration.inHours;
  final m = duration.inMinutes.remainder(60);
  final s = duration.inSeconds.remainder(60);

  if (h > 0) {
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  } else if (m > 0) {
    return '${m}m ${s.toString().padLeft(2, '0')}s';
  } else {
    return '${s}s';
  }
}

MetricSummary scaleMetric(MetricSummary metric, double factor) {
  return (
    sum: metric.sum * factor,
    average: metric.average != null ? metric.average! * factor : null,
    min: metric.min != null ? metric.min! * factor : null,
    max: metric.max != null ? metric.max! * factor : null,
    count: metric.count,
  );
}



String formatDateTime(
  DateTime date, {
  bool showDate = true,
  bool showTime = false,
  bool showMonthName = false,
  bool use12HourFormat = true,
}) {
  const months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  String formatDate() {
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year;

    if (showMonthName) {
      return '$day ${months[date.month - 1]} $year';
    }

    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/$year';
  }

  String formatTime() {
    final hour = use12HourFormat
        ? (date.hour % 12 == 0 ? 12 : date.hour % 12)
        : date.hour;

    final minutes = date.minute.toString().padLeft(2, '0');

    if (use12HourFormat) {
      final period = date.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minutes $period';
    }

    return '${hour.toString().padLeft(2, '0')}:$minutes';
  }

  if (!showDate && !showTime) return '';

  if (showDate && showTime) {
    return '${formatDate()} - ${formatTime()}';
  }

  return showDate ? formatDate() : formatTime();
}
