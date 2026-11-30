import 'package:salud_ulv_app/src/core/models/streak.dart';

abstract class StreakState {
  const StreakState();
}

class StreakInitial extends StreakState {
  const StreakInitial();
}

class StreakLoaded extends StreakState {
  const StreakLoaded(this.summary);

  final StreakSummary summary;
}

class StreakError extends StreakState {
  const StreakError(this.message);

  final String message;
}
