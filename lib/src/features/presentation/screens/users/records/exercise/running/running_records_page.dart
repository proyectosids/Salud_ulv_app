import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_exercise.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_samples.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_records_view.dart';

// UC-203 · PANTALLA DE PROGRESO DE RUNNING (archivo reescrito)
//
// Qué cambió: la interfaz (antes ~580 líneas con mapa a pantalla completa,
// hoja deslizable y gráficas apiladas) ahora vive en AerobicRecordsView, que
// sigue el mismo diseño "Actividad" que caminatas. Esta página conserva solo
// lo propio de running: sus BLoCs con RunningRepo / RunningSamplesRepo y la
// velocidad promedio de su modelo.
class RunningRecordsPage extends StatelessWidget {
  const RunningRecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => ExerciseGetAllBLoc(
            allExerciseUseCase: GetAllExerciseUseCase(
              RunningRepo(),
              CurrentUserSession(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => ExerciseGetSamplesBLoc(
            getRecentSamplesUseCase: GetSamplesUseCase(RunningSamplesRepo()),
          ),
        ),
      ],

      child: AerobicRecordsView<Running>(
        averageSpeedOf: (running) => running.avgSpeed,
      ),
    );
  }
}
