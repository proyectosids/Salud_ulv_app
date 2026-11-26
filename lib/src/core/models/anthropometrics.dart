

class Anthropometrics{
  String? anthropometricID;
  String? userID;
  final double? height;
  final double? weight;
  final double? smm;
  final double? fatMass;
  final double? bodyFatPercentage;
  double? bmi;
  final double? whr;
  DateTime? registeredAt;

  Anthropometrics({
    this.anthropometricID,
    this.userID,
    this.height,
    this.weight,
    this.smm,
    this.fatMass,
    this.bodyFatPercentage,
    this.bmi,
    this.whr,
    this.registeredAt
  });

  // CAMBIO (envío): solo se envían a la API los registros con datos avanzados.
  // La masa de grasa puede ser 0 (es un valor permitido), por eso no se exige
  // mayor que 0. La API aplica la misma regla.
  bool get hasAdvancedData =>
      (smm ?? 0) > 0 && (bodyFatPercentage ?? 0) > 0 && (whr ?? 0) > 0;
}





/// Dominio: definición fija de las métricas antropométricas.
/// Solo datos, sin comportamiento.

const Map<String, ({num min, num max})> basicAnthroRanges = {
  'Altura': (min: 100, max: 200), 
  'Peso': (min: 30, max: 150), 
  'IMC': (min: 15, max: 45),
};

// CAMBIO (IMC): cálculo y validación del IMC, compartidos por el caso de uso
// y la pantalla de registro básico.

/// IMC = peso (kg) / altura (m)², redondeado a un decimal.
double calculateBmi({required double weightKg, required double heightCm}) {
  final heightM = heightCm / 100;
  return double.parse((weightKg / (heightM * heightM)).toStringAsFixed(1));
}

bool isBmiInRange(double bmi) =>
    bmi >= basicAnthroRanges['IMC']!.min &&
    bmi <= basicAnthroRanges['IMC']!.max;



// UC-005 · MODELO
// Rangos permitidos para los datos antropométricos avanzados.
// Se mantienen los mismos límites que usaba la pantalla anterior
// (register_anthro_page.dart). Se declaran en un archivo nuevo para no
// modificar anthropometrics.dart (donde vive `basicAnthroRanges`).
//
// Altura, peso e IMC NO van aquí: ya son parte de `basicAnthroRanges`.
 
const Map<String, ({num max, num min})> advancedAnthroRanges = {
  'SMM': (min: 20, max: 50), // Masa músculo esquelética (kg)
  'MasaGrasa': (min: 0, max: 15), // Masa de grasa (kg)
  'PorcentajeGrasa': (min: 5, max: 40), // % de grasa corporal
  'ICC': (min: 0.5, max: 1.5), // Índice cintura-cadera
};


// CAMBIO (indicadores): posición de un valor respecto a su rango normal. Los
// límites cuentan como normales, igual que en EvalAnthroUseCase.
enum AnthroLevel { low, normal, high }

AnthroLevel anthroLevel(num value, ({num min, num max}) range) {
  if (value < range.min) return AnthroLevel.low;
  if (value > range.max) return AnthroLevel.high;
  return AnthroLevel.normal;
}

class AnthroMetric {
  const AnthroMetric({
    required this.key,
    required this.title,
    required this.unit,
    required this.min,
    required this.max,
  });

  /// Llave usada para ligar el dato con su métrica.
  final String key;
  final String title;
  final String unit;

  /// Rango normal.
  final num min;
  final num max;
}

abstract final class AnthroMetrics {
  static const Map<String, AnthroMetric> men = {
    'Masa Músculo Esquelética': AnthroMetric(
      key: 'Masa Músculo Esquelética',
      title: 'Masa músculo esquelética',
      unit: 'kg',
      min: 33,
      max: 40,
    ),
    'Masa grasa': AnthroMetric(
      key: 'Masa grasa',
      title: 'Masa grasa',
      unit: 'kg',
      min: 1,
      max: 10,
    ),
    'Porcentaje grasa': AnthroMetric(
      key: 'Porcentaje grasa',
      title: 'Grasa corporal',
      unit: '%',
      min: 8,
      max: 24,
    ),
    'IMC': AnthroMetric(
      key: 'IMC',
      title: 'Índice de masa corporal',
      unit: 'kg/m²',
      min: 20,
      max: 30,
    ),
    'ICC': AnthroMetric(
      key: 'ICC',
      title: 'Índice cintura-cadera',
      unit: '',
      min: 0.75,
      max: 0.93,
    ),
  };

  static const Map<String, AnthroMetric> women = {
    'Masa Músculo Esquelética': AnthroMetric(
      key: 'Masa Músculo Esquelética',
      title: 'Masa músculo esquelética',
      unit: 'kg',
      min: 24,
      max: 30,
    ),
    'Masa grasa': AnthroMetric(
      key: 'Masa grasa',
      title: 'Masa grasa',
      unit: 'kg',
      min: 1,
      max: 10,
    ),
    'Porcentaje grasa': AnthroMetric(
      key: 'Porcentaje grasa',
      title: 'Grasa corporal',
      unit: '%',
      min: 21,
      max: 31,
    ),
    'IMC': AnthroMetric(
      key: 'IMC',
      title: 'Índice de masa corporal',
      unit: 'kg/m²',
      min: 18.5,
      max: 30,
    ),
    'ICC': AnthroMetric(
      key: 'ICC',
      title: 'Índice cintura-cadera',
      unit: '',
      min: 0.55,
      max: 0.85,
    ),
  };
}