// UC-202 · PLUGIN LOCAL DEL PODÓMETRO NATIVO (archivo nuevo)
//
// Este plugin no tiene API en Dart: solo registra, del lado de Android, el
// EventChannel que ya leía PlatformStepCounter
// (lib/src/core/data/source/local/sensors/platform_step_counter.dart).
//
// Por qué existe: antes ese canal se registraba en MainActivity y, por tanto,
// solo existía en el motor de Flutter de la pantalla. La caminata ahora corre en
// el servicio en segundo plano de Android (para seguir con la app cerrada), que
// usa su propio motor de Flutter y no podía leer el podómetro. Como plugin, el
// canal se registra automáticamente en cada motor que crea la app.

/// Nombre del canal; debe coincidir con el de PlatformStepCounter.
const String nativeStepChannelName = 'com.azaiulv.salud_ulv_app/steps';
