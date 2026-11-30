// UC-403 · IMAGEN DE LOS GRUPOS · contrato (archivo nuevo)

import 'dart:typed_data';

import 'package:salud_ulv_app/src/core/models/group.dart';

abstract class IGroupImageRepo {
  /// La imagen guardada en el teléfono o, si falta, descargada. null si no se
  /// puede cargar (se muestra un fondo de color).
  Future<Uint8List?> load(GroupImageRef image);
}
