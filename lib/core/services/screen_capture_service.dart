import 'dart:async';
import 'dart:io' show Platform;

import 'package:conduit_core/features/chat/voice_mode/voice_mode_ports.dart';
import 'package:flutter/foundation.dart';

import '../../platform/conduit_platform_apis.g.dart';

/// The call's screen capture, over Pigeon: a ReplayKit broadcast extension on
/// iOS, `MediaProjection` on Android.
class PlatformScreenCapture
    implements ScreenCapturePort, ScreenCaptureFlutterApi {
  PlatformScreenCapture({ScreenCaptureHostApi? host})
    : _host = host ?? ScreenCaptureHostApi() {
    ScreenCaptureFlutterApi.setUp(this);
  }

  final ScreenCaptureHostApi _host;
  final _sharing = StreamController<bool>.broadcast();

  @override
  bool get isSupported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  @override
  Stream<bool> get sharing => _sharing.stream;

  @override
  void onSharingChanged(bool sharing) => _sharing.add(sharing);

  @override
  Future<ScreenCaptureStart> start() async => switch (await _host.start()) {
    PlatformScreenCaptureStart.started => ScreenCaptureStart.started,
    PlatformScreenCaptureStart.awaitingUser => ScreenCaptureStart.awaitingUser,
    PlatformScreenCaptureStart.denied => ScreenCaptureStart.denied,
  };

  @override
  Future<void> stop() => _host.stop();

  @override
  Future<Uint8List?> latestFrame() => _host.latestFrame();

  void dispose() {
    ScreenCaptureFlutterApi.setUp(null);
    unawaited(_sharing.close());
  }
}
