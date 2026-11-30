import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:salud_ulv_app/src/core/data/source/local/sqflite/member_repo.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/evaluate_anthro.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_byfield_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/getall_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/add_advan_anthro_page.dart';
// UC-304: historial completo
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/anthro_full_list_page.dart';
// UC-303: pantalla de selección de registros a comparar
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/compare_anthro_select_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_basic_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/empty_anthro_page.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';
// CAMBIO (indicadores): todos los datos usan AnthroRangeIndicator
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_range_indicator.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/containers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/data_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
// CAMBIO (rediseño de avisos): los avisos de esta pantalla usan CustomSnackBar.
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

// CAMBIO (UC-304): botón "Historial completo" y apertura en un registro
// concreto ([initialRecordID]), usada al tocar uno del historial.
class AnthroRecordsPage extends StatelessWidget {
  const AnthroRecordsPage({
    super.key,
    this.initialRecordID,
    this.showHistoryButton = true,
  });

  /// UC-304: registro en el que abre la pantalla; por defecto, el más reciente.
  final String? initialRecordID;

  /// UC-304: false cuando la pantalla se abrió desde el propio historial.
  final bool showHistoryButton;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => GetAnthroAllBloc(
            getallAnthroUsecase: GetallAnthroUsecase(
              AnthroLocalStorage(),
              CurrentUserSession(),
            ),
          ),
        ),
        BlocProvider(
          create: (context) => GetAnthroByFieldBloc(
            getByfieldAnthroUsecase: GetByfieldAnthroUsecase(
              AnthroLocalStorage(),
              CurrentUserSession(),
            ),
          ),
        ),
        BlocProvider(
          create: (context) => EvalRecentAnthroBloc(
            checkRecentAnthroUseCase: EvalAnthroUseCase(
              AnthroLocalStorage(),
              CurrentUserSession(),
              MemberLocalRepo(),
            ),
          ),
        ),
      ],
      child: _AnthroRecordsPage(
        initialRecordID: initialRecordID,
        showHistoryButton: showHistoryButton,
      ),
    );
  }
}

class _AnthroRecordsPage extends StatefulWidget {
  const _AnthroRecordsPage({
    required this.initialRecordID,
    required this.showHistoryButton,
  });

  final String? initialRecordID;
  final bool showHistoryButton;

  @override
  State<_AnthroRecordsPage> createState() => _AnthroRecordsPageState();
}

class _AnthroRecordsPageState extends State<_AnthroRecordsPage> {
  final _formKey = GlobalKey<FormState>();

  List<Anthropometrics> records = [];

  int _index = 0;

  // UC-304: registro pedido que todavía no se ha ubicado en la lista.
  late String? _pendingRecordID = widget.initialRecordID;

  bool get _hasPrevious => _index > 0;
  bool get _hasNext => _index < records.length - 1;

  @override
  void initState() {
    super.initState();
    _loadAnthroData();
  }

  /// Consulta nuevamente los registros y su evaluación.
  ///
  /// Se ejecuta al entrar a la pantalla y al regresar de registrar
  /// información antropométrica.
  void _loadAnthroData() {
    context.read<GetAnthroAllBloc>().add(AnthroGetAllEvent());
    // context.read<EvalRecentAnthroBloc>().add(AnthroEvaluationEvent());
  }

  void _refreshAnthroData() {
    if (!mounted) return;

    setState(() {
      _index = 0;
    });

    _loadAnthroData();
  }

  Future<void> _openBasicRegistration() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => RegisterBasicAnthroPage()),
    );

    if (!mounted) return;

    // Se actualiza al regresar, independientemente de cómo cierre
    // la pantalla de registro.
    _refreshAnthroData();
  }

  Future<void> _openAdvancedRegistration(Anthropometrics record) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddAdvancedAnthroPage(record: record),
      ),
    );

    if (!mounted) return;

    _refreshAnthroData();
  }

  // UC-303: paso 1 del flujo, el usuario presiona "Comparar registros".
  // No hay que refrescar al volver: comparar no modifica ningún registro.
  void _openComparison() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CompareAnthroSelectPage()),
    );
  }

  // UC-304: paso 1 del flujo, el usuario presiona "Historial completo". Al
  // volver se refresca: desde el historial se pueden agregar datos.
  Future<void> _openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AllAnthroRecordsPage()),
    );

    if (!mounted) return;

    _refreshAnthroData();
  }

  void _goPrevious() {
    if (!_hasPrevious) return;

    setState(() {
      _index--;
      // context.read<EvalRecentAnthroBloc>().add(AnthroEvaluationEvent());
    });
  }

  void _goNext() {
    if (!_hasNext) return;

    setState(() {
      _index++;
      // context.read<EvalRecentAnthroBloc>().add(AnthroEvaluationEvent());
    });
  }

  // CAMBIO (indicadores): rango de IMC según el sexo. Mientras no se haya
  // evaluado se usa el de hombre (misma regla que sin sexo registrado).
  ({num min, num max}) _bmiRange(AnthroState state) {
    final ranges = switch (state) {
      AnthroEvaluated() => state.anthroRanges,
      AnthroRangesLoaded() => state.anthroRanges,
      _ => null,
    };
    final fallback = AnthroMetrics.men['IMC']!;

    return ranges?['IMC'] ?? (min: fallback.min, max: fallback.max);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: CustomTextWidget(
          label: 'Antropometría',
          fontWeight: FontWeight.w700,
          fontSize: context.fontsSize.headline,
          // textAlign: .center,
        ),
      ),
      body: SafeArea(
        top: true,
        bottom: true,
        child: MultiBlocListener(
          listeners: [
            BlocListener<GetAnthroAllBloc, AnthroState>(
              listener: (context, state) {
                if (state is AnthroError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),
            BlocListener<GetAnthroByFieldBloc, AnthroState>(
              listener: (context, state) {
                if (state is AnthroError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),
            BlocListener<EvalRecentAnthroBloc, AnthroState>(
              listener: (context, state) {
                if (state is AnthroError) {
                  debugPrint(
                    'Error al evaluar antropometría: ${state.message}',
                  );
                }
              },
            ),
          ],
          child: BlocBuilder<GetAnthroAllBloc, AnthroState>(
            builder: (context, state) {
              if (state is AnthroLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state is AnthroListLoaded) {
                if (state.data == null || state.data!.isEmpty) {
                  records = [];
                  return EmptyAnthroPage();
                }

                

                records = state.data!;

                // UC-304: abre en el registro pedido, solo la primera vez.
                if (_pendingRecordID != null) {
                  final found = records.indexWhere(
                    (r) => r.anthropometricID == _pendingRecordID,
                  );
                  if (found >= 0) _index = found;
                  _pendingRecordID = null;
                }

                // Evita acceder a un índice que ya no existe
                // después de actualizar la lista.
                if (_index >= records.length) {
                  _index = records.length - 1;
                }

                if (_index < 0) {
                  _index = 0;
                }

                final current = records[_index];
                context.read<EvalRecentAnthroBloc>().add(AnthroEvaluationEvent(current.anthropometricID!));

                // debugPrint('Data in UI ------');
                // debugPrint(current.anthropometricID);
                // debugPrint(current.height.toString());
                // debugPrint(current.weight.toString());
                // debugPrint(current.smm.toString());
                // debugPrint(current.bodyFatPercentage.toString());
                // debugPrint(current.fatMass.toString());
                // debugPrint(current.bmi.toString());
                // debugPrint(current.whr.toString());

                return SingleChildScrollView(
                  key: _formKey,
                  child: Padding(
                    padding: EdgeInsets.all(context.spacing.md),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        RecordListPaginator(
                          title: formatDateWithWord(current.registeredAt!),
                          subtitle: formatTime(current.registeredAt!),
                          amountItems:
                              'Registro ${_index + 1} de ${records.length}',
                          hasPrevious: _hasPrevious,
                          hasNext: _hasNext,
                          onPrevious: _goPrevious,
                          onNext: _goNext,
                        ),

                        SizedBox(height: context.spacing.lg),

                        // ── Historial completo (UC-304) ─────────────
                        if (widget.showHistoryButton) ...[
                          SimpleButton(
                            label: 'Historial completo',
                            fontWeight: FontWeight.w700,
                            sameColorAsBorder: true,
                            color: context.colors.tertiary,
                            textColor: context.colors.textAlt,
                            fullWidth: true,
                            onPressed: _openHistory,
                          ),
                          SizedBox(height: context.spacing.sm),
                        ],

                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SimpleButton(
                              onPressed: _openBasicRegistration,
                              label: 'Agrega más datos',
                              fullWidth: true,
                              fontSize: context.fontsSize.details,
                            ),

                            // UC-303: opción "comparar". Es una acción
                            // secundaria, por eso usa el estilo de superficie
                            // y no el color principal del botón de arriba.
                            SizedBox(height: context.spacing.sm),

                            SimpleButton(
                              onPressed: _openComparison,
                              label: 'Comparar registros',
                              fullWidth: true,
                              fontSize: context.fontsSize.details,
                              color: context.colors.surface,
                              borderColor: context.colors.border,
                              textColor: context.colors.textPrimary,
                            ),

                            SizedBox(height: context.spacing.md),

                            BackgroundContainer(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CustomTextWidget(
                                    label: 'Datos básicos',
                                    fontSize: context.fontsSize.title,
                                    fontWeight: FontWeight.w700,
                                    textAlign: TextAlign.start,
                                  ),

                                  SizedBox(height: context.spacing.md),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    mainAxisSize: MainAxisSize.max,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      CustomTextWidget(
                                        labelPrefix: 'Altura',
                                        prefixFontWeight: FontWeight.normal,
                                        label: (current.height ?? 0)
                                            .toStringAsFixed(1),
                                        fontWeight: FontWeight.w700,
                                        fontSize: context.fontsSize.headline,
                                        vertical: true,
                                        labelSuffix: 'cm',
                                        textAlign: TextAlign.start,
                                      ),

                                      CustomTextWidget(
                                        labelPrefix: 'Peso',
                                        prefixFontWeight: FontWeight.normal,
                                        label: (current.weight ?? 0)
                                            .toStringAsFixed(1),
                                        fontWeight: FontWeight.w700,
                                        fontSize: context.fontsSize.headline,
                                        vertical: true,
                                        labelSuffix: 'kg',
                                        textAlign: TextAlign.start,
                                      ),
                                    ],
                                  ),

                                  CustomDivider(),

                                  SizedBox(height: context.spacing.lg),

                                  // CAMBIO (indicadores): antes tenía una escala
                                  // fija de prueba (0 a 20).
                                  if (current.bmi != null)
                                    BlocBuilder<
                                      EvalRecentAnthroBloc,
                                      AnthroState
                                    >(
                                      // Al cambiar de registro se conserva el
                                      // rango mientras se vuelve a evaluar.
                                      buildWhen: (_, state) =>
                                          state is! AnthroLoading,
                                      builder: (context, evaluationState) =>
                                          AnthroRangeIndicator(
                                            metricKey: 'IMC',
                                            value: current.bmi!,
                                            range: _bmiRange(evaluationState),
                                          ),
                                    ),
                                ],
                              ),
                            ),

                            SizedBox(height: context.spacing.xl),

                            BlocBuilder<EvalRecentAnthroBloc, AnthroState>(
                              builder: (context, evaluationState) {
                                if (evaluationState is AnthroEvaluated) {
                                  final anthroRanges =
                                      evaluationState.anthroRanges!;

                                  // CAMBIO (indicadores): se quitó el IMC de
                                  // aquí; ya se muestra en "Datos básicos".
                                  final currentValues = {
                                    'Peso': current.weight,
                                    'Masa Músculo Esquelética': current.smm,
                                    'Masa grasa': current.fatMass,
                                    'Porcentaje grasa':
                                        current.bodyFatPercentage,
                                    'ICC': current.whr,
                                  };

                                  // Solo se muestran indicadores para los
                                  // valores que realmente existen en el registro.
                                  final availableEntries = anthroRanges.entries
                                      .where(
                                        (entry) =>
                                            currentValues[entry.key] != null,
                                      )
                                      .toList();

                                  return BackgroundContainer(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        CustomTextWidget(
                                          label: 'Datos avanzados',
                                          fontSize: context.fontsSize.title,
                                          fontWeight: FontWeight.w700,
                                          textAlign: TextAlign.start,
                                        ),

                                        SizedBox(height: context.spacing.md),

                                        // CAMBIO (indicadores): mismo formato
                                        // que el IMC, separados por una línea.
                                        for (final (i, entry)
                                            in availableEntries.indexed) ...[
                                          if (i > 0) ...[
                                            CustomDivider(),
                                            SizedBox(
                                              height: context.spacing.lg,
                                            ),
                                          ],

                                          AnthroRangeIndicator(
                                            metricKey: entry.key,
                                            value: currentValues[entry.key]!,
                                            range: entry.value,
                                          ),

                                          SizedBox(height: context.spacing.md),
                                        ],

                                        SizedBox(height: context.spacing.sm),

                                        Center(
                                          child: Column(
                                            children: [
                                              CustomTextWidget(
                                                label:
                                                    'Para una evaluación precisa ingresa tu sexo en',
                                                fontSize:
                                                    context.fontsSize.details,
                                              ),

                                              SizedBox(
                                                height: context.spacing.xs,
                                              ),

                                              GestureDetector(
                                                onTap: () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (context) =>
                                                          const ProfileMainPage(),
                                                    ),
                                                  );
                                                },
                                                child: CustomTextWidget(
                                                  label: 'Datos personales',
                                                  fontSize:
                                                      context.fontsSize.details,
                                                  color: context.colors.low,
                                                  underline: true,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }

                                return Center(
                                  child: Column(
                                    children: [
                                      CustomTextWidget(
                                        label:
                                            'Para observar la evaluación de datos antropométricos más avanzados, consulta al departamento de Salud ULV o Nutrición ULV',
                                        fontSize: context.fontsSize.body,
                                      ),

                                      SizedBox(height: context.spacing.md),

                                      SimpleButton(
                                        label: 'Agregar datos',
                                        fullWidth: true,
                                        onPressed: () =>
                                            _openAdvancedRegistration(current),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (state is AnthroError) {
                return Center(
                  child: CustomTextWidget(
                    label: state.message,
                    fontSize: context.fontsSize.body,
                  ),
                );
              }

              return const Center(child: CircularProgressIndicator());
            },
          ),
        ),
      ),
    );
  }
}
