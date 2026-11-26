package com.azaiulv.salud_ulv_app

import io.flutter.embedding.android.FlutterActivity

// UC-202: el canal del podómetro nativo ("com.azaiulv.salud_ulv_app/steps") ya no
// se registra aquí. Lo registra el plugin local native_step_channel
// (packages/native_step_channel) en TODOS los motores de Flutter de la app,
// incluido el del servicio en segundo plano, donde ahora corre la caminata en
// Android. Antes solo existía en el motor de esta Activity y el servicio no
// podía leer el podómetro. La lógica del contador se movió sin cambios.
class MainActivity : FlutterActivity()
