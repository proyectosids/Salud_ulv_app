# UC-202: ServiceWakeLockHandler (NativeStepChannelPlugin.kt) lee por reflexión el
# campo estático donde flutter_background_service guarda su wake lock, para
# soltarlo cuando no hay ninguna actividad. Sin esta regla, la minificación de
# release podría renombrar o quitar el campo y la reflexión dejaría de funcionar.
-keepclassmembers class id.flutter.flutter_background_service.BackgroundService {
    public static volatile android.os.PowerManager$WakeLock lockStatic;
}
