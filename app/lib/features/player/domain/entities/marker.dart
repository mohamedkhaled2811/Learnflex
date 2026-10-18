/// Timeline markers for unknown and saved words (SPEC › Timeline): one per occurrence, merged
/// when close.
library;

/// [saved]: the word is in the learner's vocabulary.
typedef Marker = ({Duration at, String term, bool expression, bool saved});

/// How near in pixels two markers may sit before they are drawn as one.
const markerClusterGap = 8.0;

/// Markers drawn as one: at [x] (the members' mean), with a count badge when there are several.
class MarkerCluster {
  MarkerCluster(this.x, this.markers);

  final double x;
  final List<Marker> markers; // in time order

  /// Expression style only when every member is an expression.
  bool get expression => markers.every((m) => m.expression);

  /// Saved style when any member is saved; it outranks the expression style.
  bool get saved => markers.any((m) => m.saved);
  Duration get first => markers.first.at;
  List<String> get terms => markers.map((m) => m.term).toSet().toList();
}

/// Groups markers on a timeline [width] px wide: a marker joins the current group while it is
/// less than [gap] px right of the group's first marker, so no group is wider than [gap].
List<MarkerCluster> clusterMarkers(
  List<Marker> markers,
  Duration total,
  double width, {
  double gap = markerClusterGap,
}) {
  if (total <= Duration.zero || width <= 0) return [];
  final sorted = [...markers]..sort((a, b) => a.at.compareTo(b.at));
  final out = <MarkerCluster>[];
  var group = <Marker>[];
  var xs = <double>[];
  void flush() {
    if (group.isEmpty) return;
    out.add(MarkerCluster(xs.reduce((a, b) => a + b) / xs.length, group));
  }

  for (final m in sorted) {
    final x =
        (m.at.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0) * width;
    if (xs.isNotEmpty && x - xs.first < gap) {
      group.add(m);
      xs.add(x);
    } else {
      flush();
      group = [m];
      xs = [x];
    }
  }
  flush();
  return out;
}
