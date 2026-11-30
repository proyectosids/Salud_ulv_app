import 'dart:convert';
import 'dart:ffi';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/anthro_dto.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/member_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/network/anthro_controller.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/evaluate_anthro.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_byfield_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_all_data_admin.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/getall_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
// import 'package:salud_ulv_app/src/core/usecase/anthropometrics/getall_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_basic_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/empty_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/dropdown.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/eval_value.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/listviews.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/table_widget.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/value_range.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/containers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/data_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
// CAMBIO (rediseño de avisos): los avisos de esta pantalla usan CustomSnackBar.
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/services/check_connection.dart';
import 'package:salud_ulv_app/src/features/services/loading_widgets_service.dart';

class MainAnthroAdminPage extends StatelessWidget {
  const MainAnthroAdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => AnthroGetAllAdminBloc(
            getallAnthroAdminUsecase: GetAllAnthroAdmin(
              AnthroMockController(),
              CheckConnection(),
            ),
          ),
        ),
      ],

      child: const _MainAnthroAdminPage(),
    );
  }
}

class _MainAnthroAdminPage extends StatefulWidget {
  const _MainAnthroAdminPage();

  @override
  State<_MainAnthroAdminPage> createState() => _MainAnthroAdminPageState();
}

class _MainAnthroAdminPageState extends State<_MainAnthroAdminPage> {
  final _formKey = GlobalKey<FormState>();
  int? selectedValue = 1;
  ChartType _chartType = ChartType.line;
  AnthropometricMetric _anthroMetric = AnthropometricMetric.weight;

  @override
  void initState() {
    super.initState();
    // context.read<GetAnthroRecentBloc>().add(AnthroGetRecentEvent());
    context.read<AnthroGetAllAdminBloc>().add(AnthroGetAllEvent());
    // context.read<EvalRecentAnthroBloc>().add(AnthroEvaluationEvent());
    // context.read<GetAnthroAllBloc>().add(A);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // backgroundColor: Colors.transparent,
      backgroundColor: context.colors.background,

      appBar: AppBar(
        backgroundColor: Colors.transparent,
        // backgroundColor: context.colors.secondary.withAlpha(125),
        // toolbarHeight: 80,
        elevation: 0,
        automaticallyImplyLeading: false,
        // leading: IconButton(
        //   icon: Icon(Icons.arrow_back_ios_new, color: context.colors.primary),
        //   onPressed: () => Navigator.pop(context),
        // ),
        // title: CustomTextWidget(
        //   label: 'Antropometría',
        //   fontWeight: .w700,
        //   fontSize: context.fontsSize.headline,
        // ),

        // centerTitle: true,
        title: CustomTextWidget(
          label: 'Datos antropométricos',
          fontSize: context.fontsSize.headline,
          fontWeight: .w700,
        ),

        // actions: [
        //   CustomIconButton(
        //     icon: Icons.add_circle_rounded,
        //     label: "Agregar",
        //     onPressed: () => Navigator.push(
        //       context,
        //       MaterialPageRoute(
        //         builder: (context) => RegisterBasicAnthroPage(),
        //       ),
        //     ),
        //   ),
        // ],
      ),

      body: SafeArea(
        top: true,
        bottom: true,

        child: MultiBlocListener(
          listeners: [
            BlocListener<AnthroGetAllAdminBloc, AnthroState>(
              listener: (context, state) {
                if (state is AnthroError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),
          ],

          child: Padding(
            padding: EdgeInsets.all(context.spacing.lg),

            child: Center(
              child: BlocBuilder<AnthroGetAllAdminBloc, AnthroState>(
                builder: (context, state) {
                  if (state is AnthroLoading) {
                    // return const SkeletonCard();
                    return const CircularProgressIndicator();
                  }

                  if (state is AnthroNotLoaded) {
                    return CustomTextWidget(
                      label: 'Los datos no fueron cargados',
                    );
                  }

                  if (state is AnthroEmpty) {
                    return CustomTextWidget(label: 'No hay datos ingresados');
                  }

                  if (state is AnthroListLoaded) {
                    final listData = state.data;
                    final lineData = listData!
                                          .map(
                                            (a) =>
                                                _anthroMetric.getValue(a) ?? 0,
                                          )
                                          .toList();

                    return SingleChildScrollView(
                      key: _formKey,
                      // clipBehavior: .antiAlias,

                      child: Column(
                        mainAxisAlignment: .center,
                        mainAxisSize: .min,

                        children: [
                          // BackgroundContainer(
                          //   child: Column(
                          //     mainAxisAlignment: .center,
                          //     mainAxisSize: .min,

                          //     children: [
                          //       CustomTextWidget(
                          //         // labelPrefix: 'Resumen',
                          //         label: 'Resumen',
                          //         fontWeight: .w700,
                          //         vertical: true,
                          //       ),
                          //     ],
                          //   ),
                          // ),
                          // SizedBox(height: context.spacing.xl),

                          // Statistics
                          BackgroundContainer(
                            child: Column(
                              mainAxisAlignment: .center,
                              mainAxisSize: .min,
                              crossAxisAlignment: .start,

                              children: [
                                CustomTextWidget(
                                  labelPrefix: 'Gráficos y estadísticas',
                                  label:
                                      'Estadísticas de ${listData!.length} registros de antropométricos',
                                  // fontWeight:  .w700,
                                  // prefixFontSize: context.fontsSize.title,
                                  vertical: true,
                                ),
                                SizedBox(height: context.spacing.lg),

                                Row(
                                  children: [
                                    Column(
                                      crossAxisAlignment: .start,
                                      children: [
                                        CustomTextWidget(
                                          label: 'Tipo de gráfica',
                                          // fontWeight: .w500,
                                        ),
                                        SizedBox(height: context.spacing.sm),
                                        CustomDropdownButton(
                                          hintText: 'Gráficas',
                                          initialValue: _chartType,

                                          onSelected: (value) {
                                            setState(() {
                                              _chartType = value;
                                            });
                                          },

                                          options: [
                                            CustomDropdownOption(
                                              label: 'Lineal',
                                              value: ChartType.line,
                                            ),
                                            CustomDropdownOption(
                                              label: 'Barras',
                                              value: ChartType.bar,
                                            ),
                                            CustomDropdownOption(
                                              label: 'Histograma',
                                              value: ChartType.histogram,
                                            ),
                                            CustomDropdownOption(
                                              label: 'Normalidad',
                                              value: ChartType.normality,
                                            ),
                                            CustomDropdownOption(
                                              label: 'Regresión',
                                              value: ChartType.regression,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    SizedBox(width: context.spacing.md),

                                    Column(
                                      crossAxisAlignment: .start,
                                      children: [
                                        CustomTextWidget(
                                          label: 'Atributos',
                                          // fontWeight: .w700,
                                        ),
                                        SizedBox(height: context.spacing.sm),

                                        CustomDropdownButton(
                                          hintText: 'Atributo antropométrico',
                                          initialValue: _anthroMetric,
                                          onSelected: (value) {
                                            setState(() {
                                              _anthroMetric = value;
                                            });
                                          },
                                          options: AnthropometricMetric.values
                                              .map((metric) {
                                                return CustomDropdownOption(
                                                  label: metric.label,
                                                  value: metric,
                                                );
                                              })
                                              .toList(),
                                        ),
                                      ],
                                    ),
                                    SizedBox(width: context.spacing.md),

                                    Column(
                                      crossAxisAlignment: .start,
                                      children: [
                                        CustomTextWidget(
                                          label: 'Tipo de estadística',
                                          // fontWeight: .w700,
                                        ),
                                        SizedBox(height: context.spacing.sm),
                                        CustomDropdownButton(
                                          hintText: 'Estadística',
                                          initialValue: 12,

                                          onSelected: (value) {
                                            setState(() {
                                              selectedValue = value;
                                            });
                                          },

                                          options: [
                                            CustomDropdownOption(
                                              label: 'Tendencia central',
                                              value: 12,
                                            ),
                                            CustomDropdownOption(
                                              label: 'Distribución',
                                              value: 11,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                SizedBox(height: context.spacing.lg),

                                Row(
                                  mainAxisSize: .max,
                                  mainAxisAlignment: .spaceBetween,

                                  children: [
                                    CustomDataChart(
                                      title:
                                          '${_anthroMetric.label} (${_anthroMetric.unit})',
                                      fill: false,
                                      width: 550,
                                      height: 300,
                                      type: _chartType,
                                      xAxisTitle: 'Cantidad',
                                      values: lineData,

                                      histogramShowCurve: true,
                                    ),

                                    BackgroundContainer(
                                      pHeight: 350,
                                      pWidth: 200,
                                      decorated: false,
                                      child: Column(
                                        crossAxisAlignment: .start,
                                        children: [
                                          CustomTextWidget(
                                            label: 'Estadísticas',
                                            fontWeight: .w700,
                                            fontSize: context.fontsSize.body,
                                          ),
                                          SizedBox(height: context.spacing.md),

                                          CustomListView(
                                            orientation: .horizontal,
                                            lines: 2,
                                            scrollable: false,

                                            widgets: [
                                              GridDataTile(
                                                label: 'Media',
                                                data:  StatisticsUtils.mean(lineData).toStringAsFixed(2),
                                              ),
                                              GridDataTile(
                                                label: 'Mediana',
                                                data: StatisticsUtils.median(lineData).toStringAsFixed(2)
                                              ),
                                              // GridDataTile(
                                              //   label: 'Moda 1',
                                              //   data: StatisticsUtils.mode1(lineData).toStringAsFixed(2)
                                              // ),
                                              // GridDataTile(
                                              //   label: 'Moda 2',
                                              //   data: StatisticsUtils.mode2(lineData).toStringAsFixed(2)
                                              // ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: context.spacing.xl),

                          BackgroundContainer(
                            // pHeight: 200,
                            child: Column(
                              mainAxisAlignment: .center,
                              mainAxisSize: .min,
                              crossAxisAlignment: .start,

                              children: [
                                CustomTextWidget(
                                  labelPrefix: 'Lista de usuarios',
                                  label:
                                      'Usuarios que han ingresado su antropometría',
                                  // fontWeight: .w700,
                                  // prefixFontSize: context.fontsSize.title,
                                  vertical: true,
                                ),
                                SizedBox(height: context.spacing.lg),

                                SizedBox(
                                  height: 300,
                                  child: DataTableView<Anthropometrics>(
                                    items: listData,
                                    cellFontSize: context.fontsSize.details,

                                    // verticalScroll: false,
                                    columns: [
                                      TableColumnDef(
                                        label: 'Matrícula',
                                        value: (a) => a.userID,
                                      ),
                                      TableColumnDef(
                                        label: 'Altura (cm)',
                                        value: (a) => a.height,
                                      ),
                                      TableColumnDef(
                                        label: 'Peso (kg)',
                                        value: (a) => a.weight,
                                      ),
                                      TableColumnDef(
                                        label: 'SMM (kg)',
                                        value: (a) => a.smm,
                                      ),
                                      TableColumnDef(
                                        label: 'Masa grasa (kg)',
                                        value: (a) => a.fatMass,
                                      ),
                                      TableColumnDef(
                                        label: 'Porcentaje de grasa (%)',
                                        value: (a) => a.bodyFatPercentage,
                                      ),
                                      TableColumnDef(
                                        label: 'IMC (kg/m2)',
                                        value: (a) => a.bmi,
                                      ),
                                      TableColumnDef(
                                        label: 'ICC',
                                        value: (a) => a.whr,
                                      ),
                                      TableColumnDef(
                                        label: 'Fecha de registro',
                                        value: (a) =>
                                            formatDateTime(a.registeredAt!),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: context.spacing.md),
                        ],
                      ),
                    );
                  }
                  return SizedBox();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}




class StatisticsUtils {
  /// Media aritmética
  static double mean(List<double> values) {
    if (values.isEmpty) return 0;

    return values.reduce((a, b) => a + b) / values.length;
  }

  /// Mediana
  static double median(List<num> values) {
    if (values.isEmpty) return 0;

    final sorted = [...values]..sort();

    final middle = sorted.length ~/ 2;

    if (sorted.length.isOdd) {
      return sorted[middle].toDouble();
    }

    return (sorted[middle - 1] + sorted[middle]) / 2;
  }

  /// Moda: devuelve todos los valores con mayor frecuencia
  static List<num> modes(List<double> values) {
    if (values.isEmpty) return [];

    final frequencies = <num, int>{};

    for (final value in values) {
      frequencies[value] = (frequencies[value] ?? 0) + 1;
    }

    final maxFrequency = frequencies.values.reduce(max);

    // Si todos aparecen una sola vez, no existe moda.
    if (maxFrequency == 1) return [];

    return frequencies.entries
        .where((entry) => entry.value == maxFrequency)
        .map((entry) => entry.key)
        .toList()
      ..sort();
  }

  /// Moda 1: primera moda
  static num? mode1(List<double> values) {
    final result = modes(values);
    return result.isNotEmpty ? result[0] : null;
  }

  /// Moda 2: segunda moda
  static num? mode2(List<double> values) {
    final result = modes(values);
    return result.length > 1 ? result[1] : null;
  }
}





enum AnthropometricMetric {
  height,
  weight,
  smm,
  fatMass,
  bodyFatPercentage,
  bmi,
  whr;

  String get label {
    switch (this) {
      case AnthropometricMetric.height:
        return 'Estatura';
      case AnthropometricMetric.weight:
        return 'Peso';
      case AnthropometricMetric.smm:
        return 'Masa muscular';
      case AnthropometricMetric.fatMass:
        return 'Masa grasa';
      case AnthropometricMetric.bodyFatPercentage:
        return 'Grasa corporal';
      case AnthropometricMetric.bmi:
        return 'IMC';
      case AnthropometricMetric.whr:
        return 'ICC';
    }
  }

  String get unit {
    switch (this) {
      case AnthropometricMetric.height:
        return 'cm';
      case AnthropometricMetric.weight:
      case AnthropometricMetric.smm:
      case AnthropometricMetric.fatMass:
        return 'kg';
      case AnthropometricMetric.bodyFatPercentage:
        return '%';
      case AnthropometricMetric.bmi:
        return 'kg/m²';
      case AnthropometricMetric.whr:
        return '';
    }
  }

  double? getValue(Anthropometrics data) {
    switch (this) {
      case AnthropometricMetric.height:
        return data.height;
      case AnthropometricMetric.weight:
        return data.weight;
      case AnthropometricMetric.smm:
        return data.smm;
      case AnthropometricMetric.fatMass:
        return data.fatMass;
      case AnthropometricMetric.bodyFatPercentage:
        return data.bodyFatPercentage;
      case AnthropometricMetric.bmi:
        return data.bmi;
      case AnthropometricMetric.whr:
        return data.whr;
    }
  }
}












class AnthroMockController implements IAnthropometricExtRepo{
  late final http.Client _client;

  AnthroMockController() {
    _client = MockClient(_mockRequest);
  }

  Uri _apiUri(String path) {
    return Uri.parse('https://api.example.test$path');
  }

  Future<http.Response> _mockRequest(http.Request request) async {
    await Future.delayed(const Duration(milliseconds: 500));

    if (request.method == 'GET' &&
        request.url.path == '/anthropometric/get/all') {
      return http.Response(
        jsonEncode({
          'data': _mockAnthropometrics,
        }),
        200,
        headers: {
          'Content-Type': 'application/json',
        },
      );
    }

    return http.Response(
      jsonEncode({
        'message': 'Endpoint not found',
      }),
      404,
    );
  }

  @override
  Future<void> send(Anthropometrics data) {
    // TODO: implement send
    throw UnimplementedError();
  }

  @override
  Future<List<Anthropometrics>?> getAll() async {
    try {
      // final response = await _client
      //     .get(
      //       _apiUri('/anthropometric/get/all'),
      //       headers: {
      //         'Content-Type': 'application/json',
      //       },
      //     )
      //     .timeout(
      //       const Duration(seconds: 5),
      //       onTimeout: () {
      //         throw Exception('Request timed out');
      //       },
      //     );

      // if (response.statusCode != 200) {
      //   debugPrint(response.statusCode.toString());
      //   throw Exception('Couldnt get data');
      // }

      final body = _mockAnthropometrics;

      debugPrint('Taking mock data from API');

      final result = (body as List)
          .map(
            (item) => AnthropometricsDTO.fromJson(
              item as Map<String, dynamic>,
            ).toDomain(),
          )
          .toList();

          debugPrint(result.toString());

          return result;
    } catch (e) {
      rethrow;
    }
  }

  void dispose() {
    _client.close();
  }

  // ─────────────────────────────────────────────
  // MOCK DATA
  // ─────────────────────────────────────────────
static final List<Map<String, dynamic>> _mockAnthropometrics = [
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 84.8,
      "smm": 41.1,
      "fatMass": 18.5,
      "bodyFatPercentage": 21.82,
      "bmi": 26.08,
      "whr": 0.87,
      "registeredAt": "2026-10-25T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 81.2,
      "smm": 42.3,
      "fatMass": 15.5,
      "bodyFatPercentage": 19.09,
      "bmi": 24.97,
      "whr": 0.84,
      "registeredAt": "2026-11-06T17:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 170,
      "weight": 70,
      "smm": 0,
      "fatMass": 0,
      "bodyFatPercentage": 0,
      "bmi": 23.1,
      "whr": 0,
      "registeredAt": "2026-11-06T03:26:38.183Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 67,
      "smm": 33,
      "fatMass": 13.7,
      "bodyFatPercentage": 20.45,
      "bmi": 23.62,
      "whr": 0.78,
      "registeredAt": "2026-11-06T18:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 175,
      "weight": 70,
      "smm": 32.5,
      "fatMass": 12.6,
      "bodyFatPercentage": 18,
      "bmi": 22.9,
      "whr": 0.84,
      "registeredAt": "2026-07-15T09:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 88.4,
      "smm": 39.9,
      "fatMass": 21.5,
      "bodyFatPercentage": 24.32,
      "bmi": 27.19,
      "whr": 0.9,
      "registeredAt": "2026-07-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 67.4,
      "smm": 32.8,
      "fatMass": 14,
      "bodyFatPercentage": 20.77,
      "bmi": 23.76,
      "whr": 0.79,
      "registeredAt": "2026-11-06T16:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 86.6,
      "smm": 40.5,
      "fatMass": 20,
      "bodyFatPercentage": 23.09,
      "bmi": 26.63,
      "whr": 0.88,
      "registeredAt": "2026-10-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 70.2,
      "smm": 31.4,
      "fatMass": 16.1,
      "bodyFatPercentage": 22.94,
      "bmi": 24.74,
      "whr": 0.82,
      "registeredAt": "2026-10-17T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 91.4,
      "smm": 38.9,
      "fatMass": 24,
      "bodyFatPercentage": 26.26,
      "bmi": 28.12,
      "whr": 0.92,
      "registeredAt": "2026-02-03T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 81.8,
      "smm": 42.1,
      "fatMass": 16,
      "bodyFatPercentage": 19.56,
      "bmi": 25.15,
      "whr": 0.84,
      "registeredAt": "2026-11-06T15:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 70.6,
      "smm": 31.2,
      "fatMass": 16.4,
      "bodyFatPercentage": 23.23,
      "bmi": 24.88,
      "whr": 0.82,
      "registeredAt": "2026-10-05T09:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 69.8,
      "smm": 31.6,
      "fatMass": 15.8,
      "bodyFatPercentage": 22.64,
      "bmi": 24.6,
      "whr": 0.82,
      "registeredAt": "2026-10-22T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 83,
      "smm": 41.7,
      "fatMass": 17,
      "bodyFatPercentage": 20.48,
      "bmi": 25.52,
      "whr": 0.85,
      "registeredAt": "2026-11-06T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 83.6,
      "smm": 41.5,
      "fatMass": 17.5,
      "bodyFatPercentage": 20.93,
      "bmi": 25.71,
      "whr": 0.86,
      "registeredAt": "2026-11-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 72.6,
      "smm": 30.2,
      "fatMass": 17.9,
      "bodyFatPercentage": 24.66,
      "bmi": 25.58,
      "whr": 0.85,
      "registeredAt": "2026-05-05T09:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 72.2,
      "smm": 30.4,
      "fatMass": 17.6,
      "bodyFatPercentage": 24.38,
      "bmi": 25.43,
      "whr": 0.84,
      "registeredAt": "2026-06-05T09:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 73,
      "smm": 30,
      "fatMass": 18.2,
      "bodyFatPercentage": 24.93,
      "bmi": 25.72,
      "whr": 0.85,
      "registeredAt": "2026-04-05T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 85.4,
      "smm": 40.9,
      "fatMass": 19,
      "bodyFatPercentage": 22.25,
      "bmi": 26.26,
      "whr": 0.87,
      "registeredAt": "2026-10-20T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 73.4,
      "smm": 29.8,
      "fatMass": 18.5,
      "bodyFatPercentage": 25.2,
      "bmi": 25.86,
      "whr": 0.86,
      "registeredAt": "2026-03-05T09:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 69.4,
      "smm": 31.8,
      "fatMass": 15.5,
      "bodyFatPercentage": 22.33,
      "bmi": 24.46,
      "whr": 0.81,
      "registeredAt": "2026-10-27T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 86,
      "smm": 40.7,
      "fatMass": 19.5,
      "bodyFatPercentage": 22.67,
      "bmi": 26.45,
      "whr": 0.88,
      "registeredAt": "2026-10-15T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 74.2,
      "smm": 29.4,
      "fatMass": 19.1,
      "bodyFatPercentage": 25.74,
      "bmi": 26.14,
      "whr": 0.87,
      "registeredAt": "2026-01-05T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 89,
      "smm": 39.7,
      "fatMass": 22,
      "bodyFatPercentage": 24.72,
      "bmi": 27.37,
      "whr": 0.9,
      "registeredAt": "2026-06-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 67.8,
      "smm": 32.6,
      "fatMass": 14.3,
      "bodyFatPercentage": 21.09,
      "bmi": 23.9,
      "whr": 0.79,
      "registeredAt": "2026-11-06T14:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 73.8,
      "smm": 29.6,
      "fatMass": 18.8,
      "bodyFatPercentage": 25.47,
      "bmi": 26,
      "whr": 0.86,
      "registeredAt": "2026-02-05T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 82.4,
      "smm": 41.9,
      "fatMass": 16.5,
      "bodyFatPercentage": 20.02,
      "bmi": 25.34,
      "whr": 0.85,
      "registeredAt": "2026-11-06T13:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 87.2,
      "smm": 40.3,
      "fatMass": 20.5,
      "bodyFatPercentage": 23.51,
      "bmi": 26.82,
      "whr": 0.89,
      "registeredAt": "2026-09-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 71.8,
      "smm": 30.6,
      "fatMass": 17.3,
      "bodyFatPercentage": 24.09,
      "bmi": 25.3,
      "whr": 0.84,
      "registeredAt": "2026-07-05T09:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 71,
      "smm": 31,
      "fatMass": 16.7,
      "bodyFatPercentage": 23.52,
      "bmi": 25.02,
      "whr": 0.83,
      "registeredAt": "2026-09-05T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 87.8,
      "smm": 40.1,
      "fatMass": 21,
      "bodyFatPercentage": 23.92,
      "bmi": 27.01,
      "whr": 0.89,
      "registeredAt": "2026-08-03T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 89.6,
      "smm": 39.5,
      "fatMass": 22.5,
      "bodyFatPercentage": 25.11,
      "bmi": 27.57,
      "whr": 0.91,
      "registeredAt": "2026-05-03T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 80.6,
      "smm": 42.5,
      "fatMass": 15,
      "bodyFatPercentage": 18.61,
      "bmi": 24.79,
      "whr": 0.83,
      "registeredAt": "2026-11-06T19:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 172,
      "weight": 85,
      "smm": 33,
      "fatMass": 25.5,
      "bodyFatPercentage": 30,
      "bmi": 28.7,
      "whr": 0.92,
      "registeredAt": "2026-04-01T08:00:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 172,
      "weight": 83.2,
      "smm": 33.4,
      "fatMass": 23.3,
      "bodyFatPercentage": 28,
      "bmi": 28.1,
      "whr": 0.91,
      "registeredAt": "2026-05-01T08:10:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 172,
      "weight": 81.5,
      "smm": 33.9,
      "fatMass": 21.2,
      "bodyFatPercentage": 26,
      "bmi": 27.5,
      "whr": 0.89,
      "registeredAt": "2026-06-01T08:05:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 92,
      "smm": 38.7,
      "fatMass": 24.5,
      "bodyFatPercentage": 25.8,
      "bmi": 28.3,
      "whr": 0.93,
      "registeredAt": "2026-06-03T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 84.2,
      "smm": 41.3,
      "fatMass": 18,
      "bodyFatPercentage": 21.38,
      "bmi": 25.89,
      "whr": 0.86,
      "registeredAt": "2026-10-30T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 69,
      "smm": 32,
      "fatMass": 15.2,
      "bodyFatPercentage": 22.03,
      "bmi": 24.32,
      "whr": 0.81,
      "registeredAt": "2026-11-01T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 90.8,
      "smm": 39.1,
      "fatMass": 23.5,
      "bodyFatPercentage": 25.88,
      "bmi": 27.93,
      "whr": 0.92,
      "registeredAt": "2026-03-03T11:30:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 90.2,
      "smm": 39.3,
      "fatMass": 23,
      "bodyFatPercentage": 25.5,
      "bmi": 27.75,
      "whr": 0.91,
      "registeredAt": "2026-04-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 71.4,
      "smm": 30.8,
      "fatMass": 17,
      "bodyFatPercentage": 23.81,
      "bmi": 25.16,
      "whr": 0.83,
      "registeredAt": "2026-08-05T09:15:00.000Z"
    },
    {
      "userCode": "224445",
      "height": 180.3,
      "weight": 92,
      "smm": 38.7,
      "fatMass": 24.5,
      "bodyFatPercentage": 26.63,
      "bmi": 28.3,
      "whr": 0.93,
      "registeredAt": "2026-01-03T11:30:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 68.2,
      "smm": 32.4,
      "fatMass": 14.6,
      "bodyFatPercentage": 21.41,
      "bmi": 24.04,
      "whr": 0.8,
      "registeredAt": "2026-11-06T12:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 68.6,
      "smm": 32.2,
      "fatMass": 14.9,
      "bodyFatPercentage": 21.72,
      "bmi": 24.18,
      "whr": 0.8,
      "registeredAt": "2026-11-05T09:15:00.000Z"
    },
    {
      "userCode": "090019",
      "height": 168.5,
      "weight": 66.6,
      "smm": 33.2,
      "fatMass": 13.4,
      "bodyFatPercentage": 20.12,
      "bmi": 23.48,
      "whr": 0.78,
      "registeredAt": "2026-11-06T20:15:00.000Z"
    }
  ];
}