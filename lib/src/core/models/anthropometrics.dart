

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
}





/// Dominio: definición fija de las métricas antropométricas.
/// Solo datos, sin comportamiento.

const Map<String, ({num min, num max})> basicAnthroRanges = {
  'Altura': (min: 100, max: 200), 
  'Peso': (min: 30, max: 150), 
  'IMC': (min: 15, max: 45), 
};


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