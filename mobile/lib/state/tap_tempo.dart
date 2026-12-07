/// Frequency from taps, one per shake. The middle gap of the last few is
/// used, so one late or doubled tap does not spoil it, and a pause longer
/// than [restart] starts again.
class TapTempo {
  TapTempo({this.keep = 9, this.restart = 2.0});

  final int keep;

  /// Seconds.
  final double restart;
  final List<double> _taps = [];

  int get taps => _taps.length;

  /// Records a tap at [seconds] and returns the frequency, Hz, once there
  /// are three taps.
  double? tap(double seconds) {
    if (_taps.isNotEmpty && seconds - _taps.last > restart) _taps.clear();
    _taps.add(seconds);
    if (_taps.length > keep) _taps.removeAt(0);
    return frequency;
  }

  double? get frequency {
    if (_taps.length < 3) return null;
    final gaps = [
      for (var i = 1; i < _taps.length; i++) _taps[i] - _taps[i - 1],
    ]..sort();
    final mid = gaps.length.isOdd
        ? gaps[gaps.length ~/ 2]
        : (gaps[gaps.length ~/ 2 - 1] + gaps[gaps.length ~/ 2]) / 2;
    return mid <= 0 ? null : 1 / mid;
  }
}
