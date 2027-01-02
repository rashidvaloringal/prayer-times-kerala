class HijriAdjustment {
  const HijriAdjustment(this.offsetDays) : assert(offsetDays >= -3 && offsetDays <= 3);

  final int offsetDays;

  DateTime apply(DateTime calculatedHijriDate) =>
      calculatedHijriDate.add(Duration(days: offsetDays));
}
