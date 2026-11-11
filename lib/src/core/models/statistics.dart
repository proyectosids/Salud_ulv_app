// ─────────────────────────────────────────────────────────
// STATISTICS RESULT
// ─────────────────────────────────────────────────────────

class StatisticsResult {
  final int totalRecords;
  final int validRecords;
  final int missingRecords;

  final CentralTendency centralTendency;
  final Dispersion dispersion;
  final Position position;
  final Distribution distribution;
  final FrequencyStatistics? frequency;

  const StatisticsResult({
    required this.totalRecords,
    required this.validRecords,
    required this.missingRecords,
    required this.centralTendency,
    required this.dispersion,
    required this.position,
    required this.distribution,
    this.frequency,
  });
}

// ─────────────────────────────────────────────────────────
// CENTRAL TENDENCY
// ─────────────────────────────────────────────────────────

abstract class Statistics{}

class CentralTendency extends Statistics{
  final double mean;
  final double median;
  final List<double> mode;

  CentralTendency({
    required this.mean,
    required this.median,
    required this.mode,
  });
}

// ─────────────────────────────────────────────────────────
// DISPERSION
// ─────────────────────────────────────────────────────────

class Dispersion extends Statistics{
  final double min;
  final double max;
  final double range;
  final double variance;
  final double standardDeviation;
  final double coefficientOfVariation;
  final double interquartileRange;

  Dispersion({
    required this.min,
    required this.max,
    required this.range,
    required this.variance,
    required this.standardDeviation,
    required this.coefficientOfVariation,
    required this.interquartileRange,
  });
}

// ─────────────────────────────────────────────────────────
// POSITION
// ─────────────────────────────────────────────────────────

class Position extends Statistics{
  final double q1;
  final double q2;
  final double q3;

  final double p5;
  final double p10;
  final double p25;
  final double p50;
  final double p75;
  final double p90;
  final double p95;

  Position({
    required this.q1,
    required this.q2,
    required this.q3,
    required this.p5,
    required this.p10,
    required this.p25,
    required this.p50,
    required this.p75,
    required this.p90,
    required this.p95,
  });
}

// ─────────────────────────────────────────────────────────
// DISTRIBUTION
// ─────────────────────────────────────────────────────────

class Distribution extends Statistics{
  final double skewness;
  final double kurtosis;
  final NormalityResult? normality;

  Distribution({
    required this.skewness,
    required this.kurtosis,
    this.normality,
  });
}

// ─────────────────────────────────────────────────────────
// NORMALITY
// ─────────────────────────────────────────────────────────

class NormalityResult extends Statistics{
  final String test;
  final double statistic;
  final double pValue;
  final double significanceLevel;
  final bool isNormal;

  NormalityResult({
    required this.test,
    required this.statistic,
    required this.pValue,
    this.significanceLevel = 0.05,
    required this.isNormal,
  });
}

// ─────────────────────────────────────────────────────────
// FREQUENCY STATISTICS
// ─────────────────────────────────────────────────────────

class FrequencyStatistics {
  final List<FrequencyItem> items;
  final int total;

  const FrequencyStatistics({
    required this.items,
    required this.total,
  });
}

// ─────────────────────────────────────────────────────────
// FREQUENCY ITEM
// ─────────────────────────────────────────────────────────

class FrequencyItem {
  final String category;

  final int absoluteFrequency;
  final double relativeFrequency;
  final double percentage;

  final int cumulativeFrequency;
  final double cumulativePercentage;

  const FrequencyItem({
    required this.category,
    required this.absoluteFrequency,
    required this.relativeFrequency,
    required this.percentage,
    required this.cumulativeFrequency,
    required this.cumulativePercentage,
  });
}