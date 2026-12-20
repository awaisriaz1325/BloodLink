/// How far away something is, shown instead of an exact distance.
enum DistanceBand {
  under2('Under 2 km'),
  from2to5('2–5 km'),
  from5to10('5–10 km'),
  from10to20('10–20 km'),
  over20('Over 20 km');

  const DistanceBand(this.label);

  final String label;

  static DistanceBand fromKm(double km) {
    if (km < 2) return under2;
    if (km < 5) return from2to5;
    if (km < 10) return from5to10;
    if (km < 20) return from10to20;
    return over20;
  }
}
