/// Hands the paired watch what it needs to ask a question on its own.
abstract interface class WatchLinkPort {
  /// Replaces the whole state the watch holds; the latest call wins.
  Future<void> publish(Map<String, String> context);
}
