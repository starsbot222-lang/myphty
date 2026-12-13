class MicLevel {
  bool get supported => false;
  Future<bool> start() async => false;

  /// RMS level 0..1.
  double level() => 0;
  void stop() {}
}
