import 'dart:convert';
import 'dart:ffi';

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
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/evaluate_recent.dart';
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
              AnthroExternalRepo(),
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
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(state.message)));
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
                                      width: 600,
                                      height: 300,
                                      type: _chartType,
                                      xAxisTitle: 'Cantidad',
                                      values: listData
                                          .map(
                                            (a) =>
                                                _anthroMetric.getValue(a) ?? 0,
                                          )
                                          .toList(),

                                      histogramShowCurve: true,
                                    ),

                                    BackgroundContainer(
                                      pHeight: 350,
                                      pWidth: 500,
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
                                            lines: 1,
                                            scrollable: false,

                                            widgets: [
                                              GridDataTile(
                                                label: 'Media',
                                                data: listData.first.fatMass
                                                    .toString(),
                                              ),
                                              GridDataTile(
                                                label: 'Mediana',
                                                data: listData.first.smm
                                                    .toString(),
                                              ),
                                              GridDataTile(
                                                label: 'Moda 1',
                                                data: listData.first.bmi
                                                    .toString(),
                                              ),
                                              GridDataTile(
                                                label: 'Moda 2',
                                                data: listData.first.weight
                                                    .toString(),
                                              ),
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
