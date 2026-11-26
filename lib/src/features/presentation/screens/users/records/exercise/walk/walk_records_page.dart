import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart'; // UC-208
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_exercise.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_samples.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_records_view.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/walk/walk_full_list_page.dart'; // UC-204

// UC-203 · PANTALLA DE PROGRESO DE CAMINATAS
//
// CAMBIO: la interfaz que estaba copiada en este archivo (AppBar, paginador y
// las tarjetas Resumen, Ruta recorrida y Estadísticas) ahora es
// AerobicRecordsView, la misma de running y ciclismo. Esta página conserva solo
// lo propio de caminata: sus BLoCs con WalkRepo / WalkSamplesRepo, el título
// y los pasos de su modelo.
class WalkRecordsPage extends StatelessWidget {
  const WalkRecordsPage({super.key, this.initialActivityID});

  /// UC-204: registro elegido en el historial completo. Al abrirse desde ahí no
  /// ofrece volver a abrir el historial (se regresa con "atrás").
  final String? initialActivityID;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => ExerciseGetAllBLoc(
            allExerciseUseCase: GetAllExerciseUseCase(
              WalkRepo(),
              CurrentUserSession(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => ExerciseGetSamplesBLoc(
            getRecentSamplesUseCase: GetSamplesUseCase(WalkSamplesRepo()),
          ),
        ),
      ],

      child: AerobicRecordsView<Walk>(
        categoryID: ExerciseCategoryIds.walk, // UC-208: meta de caminata
        initialActivityID: initialActivityID, // UC-204
        historyBuilder: initialActivityID == null // UC-204
            ? (_) => const AllWalkRecordsPage()
            : null,
        title: 'Caminatas',
        stepsOf: (walk) => walk.steps,
      ),
    );
  }
}
