/// Tiempo que falta para las próximas 12 am (hora local).
Duration delayUntilNextMidnight(DateTime now) =>
    DateTime(now.year, now.month, now.day + 1).difference(now);
