import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/config/motivation_messages.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/motivation_reminder_store.dart';
import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';
import 'package:salud_ulv_app/src/core/repositories/services/motivation_notification_service.dart';
import 'package:salud_ulv_app/src/core/services/motivation_reminder_plan.dart';
import 'package:salud_ulv_app/src/core/usecase/notifications/motivation_reminder_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/motivation_reminder_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/motivation_reminder_gate.dart';
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';
import 'package:salud_ulv_app/src/features/services/notification_theme_color.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotifications implements IMotivationNotificationService {
  bool granted = true;
  bool fail = false;
  List<PlannedReminder> scheduled = const [];
  // Como en el teléfono: programar con un identificador usado lo reemplaza.
  final pending = <int, PlannedReminder>{};
  int cancels = 0;
  int settingsOpened = 0;

  @override
  Future<bool> requestPermission() async => granted;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async {
    if (fail) throw Exception('schedule');
    scheduled = reminders;
    for (final reminder in reminders) {
      pending[reminder.id] = reminder;
    }
  }

  @override
  Future<void> cancel() async {
    cancels++;
    scheduled = const [];
    pending.clear();
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  late _FakeNotifications notifications;
  late MotivationReminderUseCase useCase;
  const store = MotivationReminderStore();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notifications = _FakeNotifications();
    useCase = MotivationReminderUseCase(
      repo: store,
      notifications: notifications,
      clock: () => DateTime(2026, 11, 28, 12),
    );
  });

  group('Qué se programa', () {
    List<PlannedReminder> plan(DateTime now, {int hour = 6, int minute = 0}) =>
        planMotivationReminders(now: now, hour: hour, minute: minute);

    test('30 días seguidos a la hora elegida, sin repetir identificador', () {
      final reminders = plan(DateTime(2026, 11, 28, 12), hour: 7, minute: 30);

      expect(reminders, hasLength(motivationReminderDays));
      expect(reminders.first.date, DateTime(2026, 11, 29, 7, 30));
      expect(reminders.last.date, DateTime(2026, 12, 28, 7, 30));
      expect(reminders.map((r) => r.id).toSet(), hasLength(30));

      // Al día siguiente de programar, el primero no cede su identificador.
      final next = plan(DateTime(2026, 11, 29, 12), hour: 7, minute: 30);
      expect(next.map((r) => r.id), isNot(contains(reminders.first.id)));
      expect(reminders.every((r) => r.title == motivationTitle), isTrue);
    });

    test('incluye hoy si la hora aún no pasa', () {
      expect(
        plan(DateTime(2026, 11, 28, 5, 59)).first.date,
        DateTime(2026, 11, 28, 6),
      );
      expect(
        plan(DateTime(2026, 11, 28, 6)).first.date,
        DateTime(2026, 11, 29, 6),
      );
    });

    test('usa los 15 mensajes antes de repetir y no cambia al reprogramar', () {
      expect(motivationMessages, hasLength(15));
      expect(motivationMessages.toSet(), hasLength(15));

      final first = plan(DateTime(2026, 11, 28));
      expect(first.take(15).map((r) => r.body).toSet(), hasLength(15));

      final later = plan(DateTime(2026, 11, 30, 9));
      final same = first.firstWhere((r) => r.date == later.first.date);
      expect(later.first.body, same.body);
      expect(later.first.id, same.id);
    });
  });

  group('Guardado y reglas', () {
    test('empieza apagado a las 6:00 e ignora valores imposibles', () async {
      expect(await store.load(), const MotivationReminder());

      SharedPreferences.setMockInitialValues({
        MotivationReminderStore.hourKey: 40,
        MotivationReminderStore.minuteKey: -1,
      });
      expect(await store.load(), const MotivationReminder());
    });

    test('sin permiso no se enciende', () async {
      notifications.granted = false;

      expect(await useCase.setEnabled(true), isNull);
      expect((await store.load()).enabled, isFalse);
      expect(notifications.scheduled, isEmpty);
    });

    test(
      'encender programa, cambiar la hora reprograma y apagar quita',
      () async {
        await useCase.setEnabled(true);
        expect(notifications.scheduled.first.date, DateTime(2026, 11, 29, 6));

        await useCase.setTime(18, 15);
        expect(
          notifications.scheduled.first.date,
          DateTime(2026, 11, 28, 18, 15),
        );

        await useCase.setEnabled(false);
        expect(notifications.scheduled, isEmpty);
        expect((await store.load()).hour, 18);
      },
    );

    test('solo los miembros reciben; cerrar sesión lo apaga', () async {
      await useCase.setEnabled(true);

      await useCase.sync(isMember: false);
      expect(notifications.scheduled, isEmpty);
      expect((await store.load()).enabled, isTrue);

      await useCase.sync(isMember: true);
      expect(notifications.scheduled, hasLength(30));

      await useCase.turnOff();
      expect(notifications.scheduled, isEmpty);
      expect((await store.load()).enabled, isFalse);
    });

    // Android entrega los avisos aproximados con retraso: si en ese rato la
    // persona abre la app (o baja la barra), el de hoy no debe perderse.
    test('volver a la app no borra el aviso de hoy que aún no llega', () async {
      var now = DateTime(2026, 11, 29, 5, 50);
      final app = MotivationReminderUseCase(
        repo: store,
        notifications: notifications,
        clock: () => now,
      );
      await app.setEnabled(true);
      final today = DateTime(2026, 11, 29, 6);
      expect(notifications.pending.values.map((r) => r.date), contains(today));

      now = DateTime(2026, 11, 29, 6, 10);
      await app.sync(isMember: true);

      expect(notifications.pending.values.map((r) => r.date), contains(today));
    });

    test('al cambiar la hora no queda el aviso con la hora anterior', () async {
      var now = DateTime(2026, 11, 29, 5, 50);
      final app = MotivationReminderUseCase(
        repo: store,
        notifications: notifications,
        clock: () => now,
      );
      await app.setEnabled(true);

      // La nueva hora de hoy ya pasó: hoy no debe quedar nada.
      await app.setTime(5, 0);

      expect(
        notifications.pending.values.where(
          (r) => r.date.day == 29 && r.date.month == 11,
        ),
        isEmpty,
      );
    });

    test('cambiar la hora el mismo día trae otro mensaje', () async {
      var now = DateTime(2026, 11, 29, 12);
      final app = MotivationReminderUseCase(
        repo: store,
        notifications: notifications,
        clock: () => now,
      );
      String next() => notifications.scheduled.first.body;

      await app.setEnabled(true);
      final seen = <String>[];
      for (var minute = 10; minute < 10 + motivationMessages.length; minute++) {
        await app.setTime(12, minute);
        seen.add(next());
      }
      // 15 pruebas seguidas el mismo día: los 15 mensajes distintos.
      expect(seen.toSet(), hasLength(motivationMessages.length));

      // Volver a la app no cambia el mensaje ya programado.
      await app.sync(isMember: true);
      expect(next(), seen.last);

      // Y al día siguiente toca otro.
      now = DateTime(2026, 11, 30, 12);
      await app.sync(isMember: true);
      expect(next(), isNot(seen.last));
    });

    test('al sincronizar, un fallo del teléfono no se propaga', () async {
      await useCase.setEnabled(true);
      notifications.fail = true;

      await expectLater(useCase.sync(isMember: true), completes);
    });
  });

  group('Toque y color', () {
    tearDown(() => openActivityRequest.value = false);

    test('solo el recordatorio pide abrir Actividades', () {
      NotificationResponse response(String? payload) => NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: payload,
      );

      handleNotificationTap(response(null));
      expect(openActivityRequest.value, isFalse);
      handleNotificationTap(response(motivationPayload));
      expect(openActivityRequest.value, isTrue);
    });

    test('el color es el de la paleta guardada', () async {
      expect(
        await loadNotificationColor(),
        AppPalette.original.light.secondary,
      );
      SharedPreferences.setMockInitialValues({
        palettePreferencesKey: AppPalette.violet.id,
      });
      expect(await loadNotificationColor(), AppPalette.violet.light.secondary);
    });
  });

  testWidgets('la compuerta sincroniza al conocer el rol y si cambia', (
    tester,
  ) async {
    final calls = <bool>[];
    Widget gate(bool? isMember) => MotivationReminderGate(
      isMember: isMember,
      sync: ({required isMember}) async => calls.add(isMember),
      child: const SizedBox(),
    );

    await tester.pumpWidget(gate(null));
    expect(calls, isEmpty);
    await tester.pumpWidget(gate(true));
    await tester.pumpWidget(gate(true));
    expect(calls, [true]);
    await tester.pumpWidget(gate(false));
    expect(calls, [true, false]);
  });

  group('Sección del Perfil', () {
    Future<MotivationReminderBloc> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bloc = MotivationReminderBloc(useCase: useCase)
        ..add(const LoadMotivationReminderEvent());
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider.value(
            value: bloc,
            child: const Scaffold(
              body: SingleChildScrollView(child: MotivationReminderSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return bloc;
    }

    test('la hora se muestra en formato de 12 horas', () {
      expect(formatReminderTime(6, 0), '6:00 a. m.');
      expect(formatReminderTime(0, 5), '12:05 a. m.');
      expect(formatReminderTime(12, 30), '12:30 p. m.');
      expect(formatReminderTime(23, 59), '11:59 p. m.');
    });

    testWidgets('al encenderlo aparece la hora y se puede abrir el reloj', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Hora'), findsNothing);

      await tester.tap(find.text('Recordatorio diario'));
      await tester.pumpAndSettle();
      expect(find.text('6:00 a. m.'), findsOneWidget);
      expect(notifications.scheduled, hasLength(30));

      await tester.tap(find.text('Hora'));
      await tester.pumpAndSettle();
      expect(find.text('Hora del recordatorio'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin permiso se explica y se ofrecen los ajustes', (
      tester,
    ) async {
      notifications.granted = false;
      await pump(tester);

      await tester.tap(find.text('Recordatorio diario'));
      await tester.pumpAndSettle();
      expect(find.text('Falta un permiso'), findsOneWidget);
      expect(find.text('Hora'), findsNothing);

      await tester.tap(find.text('Abrir ajustes'));
      await tester.pumpAndSettle();
      expect(notifications.settingsOpened, 1);
    });

    testWidgets('encendido pero bloqueado en el teléfono lo avisa', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        MotivationReminderStore.enabledKey: true,
      });
      notifications.granted = false;
      await pump(tester);

      expect(
        find.text('Las notificaciones están desactivadas en el teléfono.'),
        findsOneWidget,
      );
      expect(find.text('Abrir ajustes'), findsOneWidget);
    });
  });
}
