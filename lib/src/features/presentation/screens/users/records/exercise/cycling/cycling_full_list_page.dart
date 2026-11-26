import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_exercise.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_samples.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_summart.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_full_history_view.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/cycling/cycling_records_page.dart';

// UC-204 · HISTORIAL COMPLETO DE CICLISMO (archivo reescrito)
//
// CAMBIO: la interfaz que estaba copiada en este archivo (pestañas Sumatoria /
// Historial) ahora es AerobicFullHistoryView, la misma de los otros dos
// ejercicios. Esta página conserva solo lo propio de ciclismo: sus BLoCs con
// CyclingRepo / CyclingSamplesRepo, el título y su pantalla de progreso.
class AllCyclingRecordsPage extends StatelessWidget {
  const AllCyclingRecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => ExerciseGetAllBLoc(
            allExerciseUseCase: GetAllExerciseUseCase(
              CyclingRepo(),
              CurrentUserSession(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => ExerciseSummaryBloc(
            getExerciseSummary: GetExerciseSummaryUseCase(
              CyclingRepo(),
              CurrentUserSession(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => ExerciseRoutesBloc(
            getSamplesUseCase: GetSamplesUseCase(CyclingSamplesRepo()),
          ),
        ),
      ],
      child: AerobicFullHistoryView<Cycling>(
        title: 'Ciclismo',
        progressPageBuilder: (activityID) =>
            CyclingRecordsPage(initialActivityID: activityID),
      ),
    );
  }
}
