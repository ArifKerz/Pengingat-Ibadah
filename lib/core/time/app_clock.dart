/// Single clock seam for deterministic date-boundary and UI tests.
abstract final class AppClock {
  static DateTime Function() now = DateTime.now;
}
