import 'dart:async';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';

class AccelerometerSensor implements IAccelerometer{

  StreamSubscription? _sub; 
  StreamController<List<double>>? _magniudeController;
  // CAMBIO (pausa): en pausa las lecturas se descartan. Pausar la suscripción
  // las acumulaba y las entregaba todas juntas al reanudar.
  bool _paused = false;


  @override
  Stream<List<double>> get magnitude => 
    (_magniudeController ??= StreamController<List<double>>.broadcast()).stream;


  @override
  Future<void> start() async{
    _magniudeController = StreamController<List<double>>.broadcast();
    _paused = false;

    // CAMBIO (pasos): 50 lecturas por segundo. Con el valor por defecto (5 por
    // segundo) no se alcanzan a distinguir los pasos, sobre todo al correr.
    _sub = userAccelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen((UserAccelerometerEvent event) {
      if (_paused) return;
      final raw = [
        event.x, 
        event.y, 
        event.z
        ];

      _magniudeController?.add(raw); // Returns raw data
    });
  }


  @override
  void pause() => _paused = true;

  @override
  void resume() => _paused = false;


  @override
  void stop() {
    _sub?.cancel();
    _sub = null;
    _magniudeController?.close();
    _magniudeController = null;
  }

  @override
  void reset() => stop();

}