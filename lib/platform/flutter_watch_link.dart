import 'package:conduit_core/ports/watch_link_port.dart';
import 'package:conduit_core/utils/debug_logger.dart';

import 'conduit_platform_apis.g.dart';

/// Sends the watch state to the iOS `WatchLinkBridge`.
class FlutterWatchLink implements WatchLinkPort {
  final _api = WatchLinkHostApi();

  @override
  Future<void> publish(Map<String, String> context) async {
    try {
      await _api.publish(context);
    } catch (error) {
      // The context carries a credential: log the failure type only.
      DebugLogger.warning(
        'publish-failed',
        scope: 'watch',
        data: {'type': error.runtimeType.toString()},
      );
    }
  }
}
