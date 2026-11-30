import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';

// UC-502: formulario de género y fecha de nacimiento (Perfil > Personales).
// La fecha se elige en un calendario y los campos usan el mismo estilo que las
// opciones del perfil (IconTextTile).

/// Abre el formulario. El diálogo usa el mismo [PersonalInfoBloc] del perfil.
Future<void> showPersonalInfoDialog(BuildContext context) {
  final bloc = context.read<PersonalInfoBloc>();
  return CustomDialog.show(
    context,
    title: 'Datos personales',
    // CAMBIO: CustomDialog ya desplaza el contenido en pantallas chicas.
    child: BlocProvider.value(value: bloc, child: const PersonalInfoForm()),
  );
}

/// Calendario en español. El idioma y los colores solo afectan al calendario.
Future<DateTime?> pickBirthDate(BuildContext context, DateTime? current) {
  final today = DateUtils.dateOnly(DateTime.now());
  // El calendario solo deja elegir edades válidas.
  final first = DateTime(today.year - maximumAge, today.month, today.day);
  final last = DateTime(today.year - minimumAge, today.month, today.day);
  var initial = current ?? DateTime(today.year - 20);
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;
  final colors = context.colors;

  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: last,
    initialEntryMode: DatePickerEntryMode.calendarOnly,
    // La primera vez se empieza por el año: es lo más lejano a hoy.
    initialDatePickerMode: current == null
        ? DatePickerMode.year
        : DatePickerMode.day,
    helpText: 'Fecha de nacimiento',
    cancelText: 'Cancelar',
    confirmText: 'Aceptar',
    builder: (pickerContext, child) {
      final theme = Theme.of(pickerContext);
      // Mismo criterio que CustomDialog para el texto sobre el color de acento.
      // CAMBIO (paletas de color): se comprueba que se lea sobre el acento.
      final onAccent = colors.readableOn(
        colors.secondary,
        preferred: theme.brightness == Brightness.dark
            ? colors.textPrimary
            : colors.textAlt,
      );

      return Localizations.override(
        context: pickerContext,
        locale: const Locale('es', 'MX'),
        delegates: GlobalMaterialLocalizations.delegates,
        child: Theme(
          data: theme.copyWith(
            textTheme: theme.textTheme.apply(
              bodyColor: colors.textPrimary,
              displayColor: colors.textPrimary,
            ),
            colorScheme: theme.colorScheme.copyWith(
              primary: colors.secondary,
              onPrimary: onAccent,
              surface: colors.surface,
              onSurface: colors.textPrimary,
              onSurfaceVariant: colors.textPrimary,
            ),
            datePickerTheme: DatePickerThemeData(
              backgroundColor: colors.surface,
              // En oscuro el color de acento no se lee como texto.
              cancelButtonStyle: theme.brightness == Brightness.dark
                  ? TextButton.styleFrom(foregroundColor: colors.textPrimary)
                  : null,
              confirmButtonStyle: theme.brightness == Brightness.dark
                  ? TextButton.styleFrom(foregroundColor: colors.textPrimary)
                  : null,
            ),
          ),
          child: child!,
        ),
      );
    },
  );
}

class PersonalInfoForm extends StatelessWidget {
  const PersonalInfoForm({super.key});

  @override
  Widget build(BuildContext context) {
    // Se espera a lo guardado: de eso depende el aviso al cambiarlo.
    return BlocBuilder<PersonalInfoBloc, PersonalInfoState>(
      builder: (context, state) {
        if (state is PersonalInfoLoading || state is PersonalInfoSaving) {
          return const Center(child: CircularProgressIndicator());
        }
        return _PersonalInfoFields(saved: state.info);
      },
    );
  }
}

class _PersonalInfoFields extends StatefulWidget {
  const _PersonalInfoFields({required this.saved});

  final PersonalInfo saved;

  @override
  State<_PersonalInfoFields> createState() => _PersonalInfoFieldsState();
}

class _PersonalInfoFieldsState extends State<_PersonalInfoFields> {
  String? _gender;
  DateTime? _dateOfBirth;
  bool _missingGender = false;
  bool _missingDate = false;

  @override
  void initState() {
    super.initState();
    _gender = widget.saved.gender;
    _dateOfBirth = widget.saved.dateOfBirth;
  }

  Future<void> _chooseDate() async {
    final picked = await pickBirthDate(context, _dateOfBirth);
    if (picked == null || !mounted) return;
    setState(() {
      _dateOfBirth = picked;
      _missingDate = false;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _missingGender = _gender == null;
      _missingDate = _dateOfBirth == null;
    });
    if (_gender == null || _dateOfBirth == null) return;

    final next = PersonalInfo(gender: _gender, dateOfBirth: _dateOfBirth);
    final bloc = context.read<PersonalInfoBloc>();
    final navigator = Navigator.of(context);

    if (widget.saved.isChangedBy(next)) {
      var confirmed = false;
      await CustomDialog.show(
        context,
        title: 'Cambiar datos personales',
        showActions: true,
        okLabel: 'Cambiar',
        onOkPressed: () => confirmed = true,
        child: const Text(
          'Cambiar estos datos sin motivo puede alterar la evaluación de tu '
          'salud y la información que recibe el administrador. ¿Continuar?',
        ),
      );
      if (!confirmed) return;
    }

    bloc.add(SavePersonalInfoEvent(next));
    navigator.pop();
  }

  Widget _genderTile(String value, String title, IconData icon) {
    final selected = _gender == value;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: _ProfileTile(
          selected: selected,
          onTap: () => setState(() {
            _gender = value;
            _missingGender = false;
          }),
          // Icono arriba: en pantallas angostas no cabe junto al texto.
          child: Column(
            children: [
              Icon(
                icon,
                size: context.iconSize.md,
                color: context.colors.secondary,
              ),
              SizedBox(height: context.spacing.xs),
              _TileText(title),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: EdgeInsets.only(bottom: context.spacing.sm),
    child: CustomTextWidget(
      label: title,
      fontSize: context.fontsSize.body,
      textAlign: TextAlign.left,
    ),
  );

  Widget _error(String message) => Padding(
    padding: EdgeInsets.only(top: context.spacing.xs),
    child: Text(
      message,
      style: TextStyle(
        color: context.colors.danger,
        fontSize: context.fontsSize.caption,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final colors = context.colors;
    final date = _dateOfBirth;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('Sexo'),
        Row(
          children: [
            _genderTile('male', 'Masculino', Icons.male),
            SizedBox(width: spacing.sm),
            _genderTile('female', 'Femenino', Icons.female),
          ],
        ),
        if (_missingGender) _error('Elige tu sexo'),
        SizedBox(height: spacing.lg),
        _sectionTitle('Fecha de nacimiento'),
        _ProfileTile(
          onTap: _chooseDate,
          child: Row(
            children: [
              Icon(
                Icons.calendar_month,
                size: context.iconSize.md,
                color: colors.secondary,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TileText(
                      date == null
                          ? 'Seleccionar fecha'
                          : formatDateWithWord(date),
                    ),
                    if (date != null)
                      Text(
                        '${ageOn(date, DateTime.now())} años',
                        style: TextStyle(
                          color: colors.textPrimary.withValues(alpha: 0.7),
                          fontSize: context.fontsSize.caption,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.secondary),
            ],
          ),
        ),
        if (_missingDate) _error('Elige tu fecha de nacimiento'),
        SizedBox(height: spacing.lg),
        SimpleButton(
          label: 'Guardar',
          onPressed: _submit,
          fullWidth: true,
          // En oscuro el texto por defecto casi no se distingue del botón.
          // CAMBIO (paletas de color): o el que se lea sobre el botón.
          textColor: Theme.of(context).brightness == Brightness.dark
              ? colors.readableOn(
                  colors.tertiary,
                  preferred: colors.textPrimary,
                )
              : null,
        ),
      ],
    );
  }
}

/// Caja con el estilo de las opciones del perfil (IconTextTile).
class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.child,
    required this.onTap,
    this.selected = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final radius = BorderRadius.circular(spacing.radiusMd);

    return Material(
      color: selected
          ? colors.secondary.withValues(alpha: 0.12)
          : colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? colors.secondary : colors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _TileText extends StatelessWidget {
  const _TileText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: context.colors.textPrimary,
      fontSize: context.fontsSize.caption,
      fontWeight: FontWeight.w500,
    ),
  );
}
