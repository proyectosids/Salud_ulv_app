import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_exercise.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_samples.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_records_view.dart';

// UC-203 · PANTALLA DE PROGRESO DE CICLISMO (archivo reescrito)
//
// Qué cambió: la interfaz (antes ~570 líneas con mapa a pantalla completa,
// hoja deslizable y gráficas apiladas) ahora vive en AerobicRecordsView, que
// sigue el mismo diseño "Actividad" que caminatas. Esta página conserva solo
// lo propio de ciclismo: sus BLoCs con CyclingRepo / CyclingSamplesRepo y la
// velocidad promedio de su modelo.
//
// showCadence: false → el rastreador de ciclismo guarda la cadencia siempre
// en 0, así que no se muestra ese dato ni su gráfica.
class CyclingRecordsPage extends StatelessWidget {
  const CyclingRecordsPage({super.key});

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
          create: (context) => ExerciseGetSamplesBLoc(
            getRecentSamplesUseCase: GetSamplesUseCase(CyclingSamplesRepo()),
          ),
        ),
      ],

      child: AerobicRecordsView<Cycling>(
        showCadence: false,
        averageSpeedOf: (cycling) => cycling.avgSpeed,
      ),
    );
  }
}
