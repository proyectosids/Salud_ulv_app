package com.azaiulv.native_step_channel

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.PowerManager
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// UC-202 · CANALES NATIVOS DE LA CAMINATA (plugin local)
//
// 1) PODÓMETRO. La lógica del contador de pasos es la misma que antes vivía en
//    MainActivity (clase StepCounterStreamHandler). Lo que cambió es DÓNDE se
//    registra: como plugin, el canal se crea en todos los motores de Flutter de
//    la app, incluido el del servicio en segundo plano de Android, que es donde
//    ahora corre la caminata y desde donde debe leerse el podómetro. Se usa el
//    contexto de la aplicación (no el de una Activity) porque en el servicio no
//    hay Activity.
//
// CAMBIO (notificaciones con color): "showSessionNotification" vuelve a dibujar
// la notificación fija del servicio con el color de la paleta (el plugin
// flutter_background_service no permite elegirlo).
//
// 2) CONTROL DEL "WAKE LOCK" DEL SERVICIO (Fase 2, modo automático). El plugin
//    flutter_background_service toma un wake lock al arrancar y nunca lo suelta.
//    Con el modo automático el servicio vive todo el día esperando movimiento y,
//    con ese seguro puesto, el procesador no podría dormir nunca (batería). Este
//    canal permite soltarlo mientras no hay actividad y tomar uno propio, con
//    límite de tiempo, mientras dura una caminata.
class NativeStepChannelPlugin : FlutterPlugin {
    private var stepChannel: EventChannel? = null
    private var stepHandler: StepCounterStreamHandler? = null
    private var powerChannel: MethodChannel? = null
    private var powerHandler: ServiceWakeLockHandler? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val streamHandler = StepCounterStreamHandler(binding.applicationContext)
        stepHandler = streamHandler
        stepChannel = EventChannel(binding.binaryMessenger, STEP_CHANNEL_NAME).also {
            it.setStreamHandler(streamHandler)
        }

        val wakeLockHandler = ServiceWakeLockHandler(binding.applicationContext)
        powerHandler = wakeLockHandler
        powerChannel = MethodChannel(binding.binaryMessenger, POWER_CHANNEL_NAME).also {
            it.setMethodCallHandler(wakeLockHandler)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        stepChannel?.setStreamHandler(null)
        // Garantiza que el sensor se libere si el motor se destruye con una
        // suscripción abierta (p. ej. al cerrarse el servicio).
        stepHandler?.onCancel(null)
        stepChannel = null
        stepHandler = null

        powerChannel?.setMethodCallHandler(null)
        powerHandler?.releaseSessionLock()
        powerChannel = null
        powerHandler = null
    }

    companion object {
        // Deben coincidir con PlatformStepCounter y ServicePowerGuard (Dart).
        const val STEP_CHANNEL_NAME = "com.azaiulv.salud_ulv_app/steps"
        const val POWER_CHANNEL_NAME = "com.azaiulv.salud_ulv_app/power"
    }
}

private class StepCounterStreamHandler(context: Context) :
    EventChannel.StreamHandler,
    SensorEventListener {
    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val stepCounter = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
    private val stepDetector = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)

    // Fase 2: variantes que despiertan al procesador SOLO cuando hay pasos. Se
    // usan en reposo (modo automático, sin actividad): con los sensores normales
    // los pasos solo se entregarían cuando el procesador despertara por otra
    // razón, y la detección llegaría con minutos de retraso. Si el teléfono no
    // las tiene se usan los normales.
    private val wakeStepCounter = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER, true)
    private val wakeStepDetector = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR, true)

    private var activeCounter: Sensor? = null
    private var activeDetector: Sensor? = null
    private var events: EventChannel.EventSink? = null
    private var counterBaseline: Long? = null
    private var confirmedSteps = 0L
    private var detectorSteps = 0L

    override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink) {
        // Sin argumentos (lo de siempre, durante una actividad): sensores normales,
        // sin retraso. Con {"idle": true}: reposo, variantes que despiertan al
        // procesador y entrega agrupada cada pocos segundos.
        val idle = (arguments as? Map<*, *>)?.get("idle") == true
        activeCounter = if (idle) wakeStepCounter ?: stepCounter else stepCounter
        activeDetector = if (idle) wakeStepDetector ?: stepDetector else stepDetector
        val maxReportLatencyUs = if (idle) IDLE_MAX_REPORT_LATENCY_US else 0

        events = eventSink
        counterBaseline = null
        confirmedSteps = 0
        detectorSteps = 0
        sensorManager.unregisterListener(this)

        if (activeCounter == null && activeDetector == null) {
            eventSink.error("STEP_SENSOR_UNAVAILABLE", "This device has no native step counter", null)
            return
        }

        try {
            activeCounter?.let {
                sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL, maxReportLatencyUs)
            }
            activeDetector?.let {
                sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL, maxReportLatencyUs)
            }
            emitReading()
        } catch (error: SecurityException) {
            eventSink.error("ACTIVITY_PERMISSION_DENIED", error.message, null)
        }
    }

    override fun onCancel(arguments: Any?) {
        sensorManager.unregisterListener(this)
        events = null
        counterBaseline = null
        confirmedSteps = 0
        detectorSteps = 0
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_STEP_DETECTOR -> {
                detectorSteps += event.values.firstOrNull()?.toLong()?.coerceAtLeast(1) ?: 1
            }
            Sensor.TYPE_STEP_COUNTER -> {
                val total = event.values.firstOrNull()?.toLong() ?: return
                val baseline = counterBaseline ?: (total - detectorSteps).coerceAtLeast(0).also {
                    counterBaseline = it
                }
                confirmedSteps = maxOf(confirmedSteps, (total - baseline).coerceAtLeast(0))
            }
            else -> return
        }
        emitReading()
    }

    private fun emitReading() {
        events?.success(
            mapOf(
                "counterAvailable" to (activeCounter != null),
                "detectorAvailable" to (activeDetector != null),
                "confirmedSteps" to confirmedSteps,
                "liveSteps" to maxOf(confirmedSteps, detectorSteps),
            ),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    private companion object {
        // En reposo los pasos se agrupan hasta 5 s antes de despertar al
        // procesador: caminar despierta el teléfono cada pocos segundos en vez de
        // en cada paso.
        const val IDLE_MAX_REPORT_LATENCY_US = 5_000_000
    }
}

// Control de los seguros de energía (wake locks) del servicio en segundo plano.
// Cada llamada es "mejor esfuerzo": si algo falla se registra y el servicio sigue
// como antes (con el seguro del plugin puesto); nunca debe tumbar el motor.
private class ServiceWakeLockHandler(private val context: Context) :
    MethodChannel.MethodCallHandler {
    private var sessionLock: PowerManager.WakeLock? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Empieza una actividad: seguro propio (con límite) para que el
            // procesador no duerma mientras se registra.
            "holdSessionLock" -> result.success(holdSessionLock())
            // Modo automático en reposo: la notificación fija del servicio pasa a
            // prioridad mínima (sin icono en la barra, en la sección silenciosa).
            "showQuietNotification" -> result.success(
                showQuietNotification(
                    call.argument<String>("title") ?: "",
                    call.argument<String>("content") ?: "",
                    call.argument<Number>("color")?.toInt(),
                ),
            )
            // La notificación de la actividad, con el color de la paleta.
            "showSessionNotification" -> result.success(
                showSessionNotification(
                    call.argument<String>("title") ?: "",
                    call.argument<String>("content") ?: "",
                    call.argument<Number>("color")?.toInt(),
                ),
            )
            // Sin actividad: se sueltan el propio y el del plugin.
            "releaseLocks" -> {
                releaseSessionLock()
                result.success(releasePluginLock())
            }
            else -> result.notImplemented()
        }
    }

    private fun holdSessionLock(): Boolean {
        return try {
            val lock = sessionLock ?: (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, LOCK_TAG)
                .also {
                    it.setReferenceCounted(false)
                    sessionLock = it
                }
            if (!lock.isHeld) lock.acquire(SESSION_LOCK_TIMEOUT_MS)
            true
        } catch (error: Throwable) {
            Log.w(TAG, "No se pudo tomar el wake lock de la actividad: ${error.message}")
            false
        }
    }

    // Android exige una notificación fija a un servicio en primer plano, pero no
    // que sea llamativa. Se actualiza la MISMA notificación del servicio (mismo
    // id) con un canal de importancia mínima: el servicio sigue en primer plano.
    // La próxima vez que el plugin actualice su texto (al empezar una actividad)
    // volverá a su canal normal.
    private fun showQuietNotification(title: String, content: String, color: Int?): Boolean {
        return try {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        QUIET_CHANNEL_ID,
                        "Registro automático (en reposo)",
                        NotificationManager.IMPORTANCE_MIN,
                    ).apply { setShowBadge(false) },
                )
                Notification.Builder(context, QUIET_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context).setPriority(Notification.PRIORITY_MIN)
            }

            fillServiceNotification(builder, title, content, color)
            manager.notify(SERVICE_NOTIFICATION_ID, builder.build())
            true
        } catch (error: Throwable) {
            Log.w(TAG, "No se pudo bajar la prioridad de la notificación: ${error.message}")
            false
        }
    }

    // Misma notificación (id y canal del plugin del servicio) con color. Solo
    // si el canal ya existe: lo crea el plugin al arrancar el servicio.
    private fun showSessionNotification(title: String, content: String, color: Int?): Boolean {
        return try {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (manager.getNotificationChannel(SERVICE_CHANNEL_ID) == null) return false
                Notification.Builder(context, SERVICE_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
            }

            fillServiceNotification(builder, title, content, color)
            manager.notify(SERVICE_NOTIFICATION_ID, builder.build())
            true
        } catch (error: Throwable) {
            Log.w(TAG, "No se pudo dar color a la notificación: ${error.message}")
            false
        }
    }

    private fun fillServiceNotification(
        builder: Notification.Builder,
        title: String,
        content: String,
        color: Int?,
    ) {
        // Icono pequeño del servicio (la app lo reemplaza por el suyo); si no
        // existe, el de la app.
        val smallIcon = context.resources
            .getIdentifier("ic_bg_service_small", "drawable", context.packageName)
            .takeIf { it != 0 } ?: context.applicationInfo.icon

        builder.setSmallIcon(smallIcon)
            .setContentTitle(title)
            .setContentText(content)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
        if (color != null) builder.setColor(color)

        context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
            builder.setContentIntent(
                PendingIntent.getActivity(
                    context,
                    QUIET_REQUEST_CODE,
                    launch,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
        }
    }

    fun releaseSessionLock() {
        try {
            sessionLock?.let { if (it.isHeld) it.release() }
        } catch (error: Throwable) {
            Log.w(TAG, "No se pudo soltar el wake lock de la actividad: ${error.message}")
        }
    }

    // flutter_background_service guarda su wake lock en un campo estático y no lo
    // suelta nunca. Se lee por reflexión (sin depender del plugin al compilar; el
    // campo se conserva con consumer-rules.pro) y se suelta cuantas veces esté
    // tomado: es un seguro con conteo de referencias.
    private fun releasePluginLock(): Boolean {
        return try {
            val field = Class.forName(PLUGIN_SERVICE_CLASS).getDeclaredField(PLUGIN_LOCK_FIELD)
            field.isAccessible = true
            val lock = field.get(null) as? PowerManager.WakeLock
            var releases = 0
            while (lock != null && lock.isHeld && releases < MAX_PLUGIN_RELEASES) {
                lock.release()
                releases++
            }
            true
        } catch (error: Throwable) {
            Log.w(TAG, "No se pudo soltar el wake lock del servicio: ${error.message}")
            false
        }
    }

    private companion object {
        const val TAG = "NativeStepChannel"
        // Canal que crea flutter_background_service cuando no se le indica otro.
        const val SERVICE_CHANNEL_ID = "FOREGROUND_DEFAULT"
        const val LOCK_TAG = "SaludUlv:walkSession"

        // Una caminata nunca dura más de un día (a las 00:00 se cierra); el límite
        // evita que un olvido deje el procesador despierto indefinidamente.
        const val SESSION_LOCK_TIMEOUT_MS = 12L * 60 * 60 * 1000

        const val PLUGIN_SERVICE_CLASS = "id.flutter.flutter_background_service.BackgroundService"
        const val PLUGIN_LOCK_FIELD = "lockStatic"
        const val MAX_PLUGIN_RELEASES = 16

        // Mismo id que usa flutter_background_service para su notificación fija
        // (foregroundServiceNotificationId por omisión).
        const val SERVICE_NOTIFICATION_ID = 112233
        const val QUIET_CHANNEL_ID = "walk_auto_idle_quiet"
        const val QUIET_REQUEST_CODE = 12
    }
}
