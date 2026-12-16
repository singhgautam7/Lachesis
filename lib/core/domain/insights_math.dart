// Small pure helpers for the heatmap and Insights.

/// Heatmap level 0 to 4. 0 only for no activity.
int heatLevel(num value, num max) {
  if (value <= 0 || max <= 0) return 0;
  final r = value / max;
  if (r > 0.75) return 4;
  if (r > 0.5) return 3;
  if (r > 0.25) return 2;
  return 1;
}

/// (to - from) / |from| * 100. Null when [from] is 0.
double? pctChange(double from, double to) => from == 0 ? null : (to - from) / from.abs() * 100;

/// Share of eligible trackers that logged on a day, 0 to 1.
double consistency(int logged, int eligible) => eligible <= 0 ? 0 : logged / eligible;
