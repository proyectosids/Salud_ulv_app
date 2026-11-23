import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/getall_usecase.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/compare_anthro_result_page.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

// UC-303 · PANTALLA DE SELECCIÓN (archivo nuevo)
// Pasos 2 y 3 del flujo normal: presenta el listado de registros y deja
// elegir dos. También cubre el flujo alterno: sin registros suficientes
// muestra "Agregue más registros para comparar" y NO muestra el listado.
//
// Reutiliza GetAnthroAllBloc / GetallAnthroUsecase (los mismos que usa
// AnthroRecordsPage), por lo que no se duplica lógica de consulta.
class CompareAnthroSelectPage extends StatelessWidget {
  const CompareAnthroSelectPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => GetAnthroAllBloc(
        getallAnthroUsecase: GetallAnthroUsecase(
          AnthroLocalStorage(),
          CurrentUserSession(),
        ),
      ),
      child: const _CompareAnthroSelectPage(),
    );
  }
}

class _CompareAnthroSelectPage extends StatefulWidget {
  const _CompareAnthroSelectPage();

  @override
  State<_CompareAnthroSelectPage> createState() =>
      _CompareAnthroSelectPageState();
}

class _CompareAnthroSelectPageState extends State<_CompareAnthroSelectPage> {
  /// IDs elegidos, en orden de selección (máximo 2).
  final List<String> _selectedIds = [];

  static const _maxSelection = 2;

  bool get _canCompare => _selectedIds.length == _maxSelection;

  @override
  void initState() {
    super.initState();
    context.read<GetAnthroAllBloc>().add(AnthroGetAllEvent());
  }

  /// Marca/desmarca un registro. Si ya hay dos elegidos, el nuevo reemplaza
  /// al que se eligió primero (así el usuario no tiene que desmarcar antes).
  void _toggleSelection(String anthropometricID) {
    setState(() {
      if (_selectedIds.contains(anthropometricID)) {
        _selectedIds.remove(anthropometricID);
        return;
      }
      if (_selectedIds.length == _maxSelection) {
        _selectedIds.removeAt(0);
      }
      _selectedIds.add(anthropometricID);
    });
  }

  void _compare() {
    if (!_canCompare) {
      CustomSnackBar.show(
        context,
        message: 'Selecciona dos registros para comparar',
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CompareAnthroResultPage(
          firstAnthropometricID: _selectedIds[0],
          secondAnthropometricID: _selectedIds[1],
        ),
      ),
    );
  }

  /// Se necesitan al menos dos registros para poder comparar.
  bool _hasEnoughRecords(AnthroState state) =>
      state is AnthroListLoaded && (state.data?.length ?? 0) >= _maxSelection;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        title: CustomTextWidget(
          label: 'Comparar registros',
          fontWeight: FontWeight.w700,
          fontSize: context.fontsSize.headline,
        ),
      ),
      body: SafeArea(
        child: BlocBuilder<GetAnthroAllBloc, AnthroState>(
          builder: (context, state) {
            if (state is AnthroLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is AnthroListLoaded) {
              final records = state.data ?? const <Anthropometrics>[];

              // Flujo alterno: sin registros suficientes no se lista nada.
              if (records.length < _maxSelection) {
                return const _NotEnoughRecordsView();
              }

              return _RecordsList(
                records: records,
                selectedIds: _selectedIds,
                onToggle: _toggleSelection,
              );
            }

            if (state is AnthroError) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(context.spacing.lg),
                  child: CustomTextWidget(
                    label: state.message,
                    fontSize: context.fontsSize.body,
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
      // La acción principal queda fija abajo para no depender del scroll.
      bottomNavigationBar: BlocBuilder<GetAnthroAllBloc, AnthroState>(
        builder: (context, state) {
          if (!_hasEnoughRecords(state)) return const SizedBox.shrink();

          return _CompareBottomBar(
            selectedCount: _selectedIds.length,
            maxSelection: _maxSelection,
            enabled: _canCompare,
            onCompare: _compare,
          );
        },
      ),
    );
  }
}

class _RecordsList extends StatelessWidget {
  const _RecordsList({
    required this.records,
    required this.selectedIds,
    required this.onToggle,
  });

  final List<Anthropometrics> records;
  final List<String> selectedIds;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return ListView.separated(
      padding: EdgeInsets.all(spacing.md),
      // +1: el primer elemento es la instrucción.
      itemCount: records.length + 1,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm + 4),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: EdgeInsets.only(bottom: spacing.xs),
            child: CustomTextWidget(
              label: 'Elige dos registros para ver cuánto cambiaron tus datos.',
              fontSize: context.fontsSize.body,
              color: context.colors.textSecondary,
            ),
          );
        }

        final record = records[index - 1];
        final id = record.anthropometricID!;
        final selectionIndex = selectedIds.indexOf(id);

        return _RecordSelectTile(
          record: record,
          // Posición (1 o 2) si está elegido; null si no.
          selectionOrder: selectionIndex == -1 ? null : selectionIndex + 1,
          onTap: () => onToggle(id),
        );
      },
    );
  }
}

class _RecordSelectTile extends StatelessWidget {
  const _RecordSelectTile({
    required this.record,
    required this.selectionOrder,
    required this.onTap,
  });

  final Anthropometrics record;
  final int? selectionOrder;
  final VoidCallback onTap;

  bool get _isSelected => selectionOrder != null;

  // Mismo criterio que EvalAnthroUseCase: smm en 0 = sin datos avanzados.
  bool get _hasAdvancedData => (record.smm ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;
    final date = record.registeredAt!;

    final summary = [
      'Peso ${(record.weight ?? 0).toStringAsFixed(1)} kg',
      'Altura ${(record.height ?? 0).toStringAsFixed(0)} cm',
      'IMC ${(record.bmi ?? 0).toStringAsFixed(1)}',
    ].join(' · ');

    return Semantics(
      button: true,
      selected: _isSelected,
      label:
          'Registro del ${formatDateWithWord(date)}, ${formatTime(date)}. $summary'
          '${_hasAdvancedData ? '. Con datos avanzados' : ''}'
          '${_isSelected ? '. Seleccionado, posición $selectionOrder' : ''}',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(spacing.radiusMd),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(spacing.radiusMd),
              border: Border.all(
                color: _isSelected ? colors.low : colors.border,
                width: _isSelected ? 2 : 1,
              ),
              boxShadow: context.shadows.sm(),
            ),
            child: Row(
              children: [
                _SelectionIndicator(order: selectionOrder),
                SizedBox(width: spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: CustomTextWidget(
                              label: formatDateWithWord(date),
                              fontSize: fonts.body,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_hasAdvancedData) ...[
                            SizedBox(width: spacing.sm),
                            const _AdvancedTag(),
                          ],
                        ],
                      ),
                      CustomTextWidget(
                        label: formatTime(date),
                        fontSize: fonts.caption,
                        color: colors.textSecondary,
                      ),
                      SizedBox(height: spacing.xs),
                      CustomTextWidget(
                        label: summary,
                        fontSize: fonts.caption,
                        color: colors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Círculo vacío cuando no está elegido; con el número de selección (1/2)
/// cuando sí. El número, además del borde, evita depender solo del color.
class _SelectionIndicator extends StatelessWidget {
  const _SelectionIndicator({required this.order});

  final int? order;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isSelected = order != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? colors.textPrimary : Colors.transparent,
        border: Border.all(
          color: isSelected ? colors.textPrimary : colors.textSecondary,
          width: 2,
        ),
      ),
      child: isSelected
          ? Text(
              '$order',
              style: TextStyle(
                color: colors.surface,
                fontSize: context.fontsSize.caption,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}

class _AdvancedTag extends StatelessWidget {
  const _AdvancedTag();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xxs,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(spacing.radiusLg),
        border: Border.all(color: colors.textSecondary),
      ),
      child: CustomTextWidget(
        label: 'Avanzado',
        fontSize: context.fontsSize.details,
        color: colors.textSecondary,
      ),
    );
  }
}

class _CompareBottomBar extends StatelessWidget {
  const _CompareBottomBar({
    required this.selectedCount,
    required this.maxSelection,
    required this.enabled,
    required this.onCompare,
  });

  final int selectedCount;
  final int maxSelection;
  final bool enabled;
  final VoidCallback onCompare;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextWidget(
                label: '$selectedCount de $maxSelection seleccionados',
                fontSize: context.fontsSize.caption,
                color: colors.textSecondary,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: spacing.sm),
              SimpleButton(
                label: 'Comparar',
                fullWidth: true,
                fontWeight: FontWeight.w700,
                onPressed: onCompare,
                // Deshabilitado: se ve apagado, pero conserva el aviso al tocar.
                color: enabled ? null : colors.surface,
                borderColor: enabled ? null : colors.border,
                textColor: enabled ? null : colors.textSecondary,
                showShadow: enabled,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flujo alterno: no hay registros suficientes (menos de dos).
class _NotEnoughRecordsView extends StatelessWidget {
  const _NotEnoughRecordsView();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.compare_arrows_rounded,
              size: context.iconSize.xxl,
              color: colors.textSecondary,
            ),
            SizedBox(height: spacing.lg),
            CustomTextWidget(
              label: 'Agregue más registros para comparar',
              fontSize: context.fontsSize.headline,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
