/// Largest triangle three buckets. Returns the indexes to keep, ascending.
/// Charts get 200 points at most (CLAUDE.md).
List<int> lttbIndexes(List<double> xs, List<double> ys, int threshold) {
  final n = xs.length;
  if (threshold >= n || threshold < 3) return [for (var i = 0; i < n; i++) i];
  final out = <int>[0];
  final every = (n - 2) / (threshold - 2);
  var a = 0;
  for (var i = 0; i < threshold - 2; i++) {
    final nextStart = ((i + 1) * every).floor() + 1;
    var nextEnd = ((i + 2) * every).floor() + 1;
    if (nextEnd > n) nextEnd = n;
    var ax = 0.0, ay = 0.0;
    for (var j = nextStart; j < nextEnd; j++) {
      ax += xs[j];
      ay += ys[j];
    }
    final cnt = nextEnd - nextStart;
    ax /= cnt;
    ay /= cnt;
    final start = (i * every).floor() + 1;
    final end = ((i + 1) * every).floor() + 1;
    var maxArea = -1.0, pick = start;
    for (var j = start; j < end; j++) {
      final area = ((xs[a] - ax) * (ys[j] - ys[a]) - (xs[a] - xs[j]) * (ay - ys[a])).abs();
      if (area > maxArea) {
        maxArea = area;
        pick = j;
      }
    }
    out.add(pick);
    a = pick;
  }
  out.add(n - 1);
  return out;
}

/// Convenience over points.
List<({double x, double y})> lttb(List<({double x, double y})> pts, int threshold) {
  final idx = lttbIndexes([for (final p in pts) p.x], [for (final p in pts) p.y], threshold);
  return [for (final i in idx) pts[i]];
}
