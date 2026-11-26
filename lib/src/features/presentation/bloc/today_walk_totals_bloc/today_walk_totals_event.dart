// UC-202 · Fase 2: eventos del progreso de hoy en el Home.

abstract class TodayWalkTotalsEvent {}

/// Vuelve a leer lo guardado hoy (al abrir el Home y al terminar una actividad).
class LoadTodayWalkTotalsEvent extends TodayWalkTotalsEvent {}
