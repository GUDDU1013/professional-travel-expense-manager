/// Pure, unit-testable transport, fuel, and fare calculation utilities.
class FuelCalculationResult {
  const FuelCalculationResult({
    required this.distanceKm,
    required this.mileageKmPerLitre,
    required this.fuelPricePerLitre,
    required this.fuelRequiredLitres,
    required this.estimatedFuelCost,
    required this.actualFuelLitres,
    required this.actualFuelCost,
  });

  final double distanceKm;
  final double mileageKmPerLitre;
  final double fuelPricePerLitre;
  final double fuelRequiredLitres;
  final double estimatedFuelCost;
  final double actualFuelLitres;
  final double actualFuelCost;

  double get costVariance => actualFuelCost - estimatedFuelCost;
  double get litreVariance => actualFuelLitres - fuelRequiredLitres;
}

abstract final class TransportCalculator {
  /// Calculates Fuel Required = Distance / Mileage and Cost = Required * Price.
  static FuelCalculationResult calculateFuel({
    required double distanceKm,
    required double mileageKmPerLitre,
    required double fuelPricePerLitre,
    double actualFuelLitres = 0.0,
    double actualFuelCost = 0.0,
  }) {
    final safeDistance = distanceKm < 0 ? 0.0 : distanceKm;
    final safePrice = fuelPricePerLitre < 0 ? 0.0 : fuelPricePerLitre;
    final requiredLitres =
        mileageKmPerLitre > 0 ? safeDistance / mileageKmPerLitre : 0.0;
    final estimatedCost = requiredLitres * safePrice;

    return FuelCalculationResult(
      distanceKm: safeDistance,
      mileageKmPerLitre: mileageKmPerLitre,
      fuelPricePerLitre: safePrice,
      fuelRequiredLitres: requiredLitres,
      estimatedFuelCost: estimatedCost,
      actualFuelLitres: actualFuelLitres,
      actualFuelCost: actualFuelCost,
    );
  }

  /// Calculates odometer distance safely when both readings are valid.
  static double odometerDistance(double startOdo, double endOdo) {
    if (endOdo <= startOdo) return 0.0;
    return endOdo - startOdo;
  }

  /// Calculates public transport total fare = (perPersonFare * passengers) + bookingCharges.
  static double calculatePublicFare({
    required double perPersonFare,
    required int passengerCount,
    double bookingCharges = 0.0,
  }) {
    final safeFare = perPersonFare < 0 ? 0.0 : perPersonFare;
    final safePassengers = passengerCount < 1 ? 1 : passengerCount;
    final safeBooking = bookingCharges < 0 ? 0.0 : bookingCharges;
    return (safeFare * safePassengers) + safeBooking;
  }
}
