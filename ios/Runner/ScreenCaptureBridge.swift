import Flutter
import ReplayKit
import UIKit

/// The app's side of the screen share: opens the system broadcast picker and
/// reads what `ScreenShareExtension` leaves in the app group.
@MainActor
final class ScreenCaptureBridge: NSObject, ConduitBridge, ScreenCaptureHostApi {
  static let shared = ScreenCaptureBridge()

  private var flutterApi: ScreenCaptureFlutterApi?
  private var appGroup: String?
  private var frameURL: URL?
  private var isSharing = false
  /// Whether a call still asks for the screen: a broadcast the user starts
  /// after it stopped asking is ended at once.
  private var wanted = false
  private var picker: RPSystemBroadcastPickerView?

  func attach(to host: ConduitBridgeHost) {
    flutterApi = ScreenCaptureFlutterApi(binaryMessenger: host.messenger)
    ScreenCaptureHostApiSetup.setUp(binaryMessenger: host.messenger, api: self)
    appGroup = host.appGroupIdentifier
    frameURL = host.appGroupContainerURL?.appendingPathComponent(ScreenShareSignal.frameFile)
    guard let appGroup else { return }
    for signal in [ScreenShareSignal.started, ScreenShareSignal.finished] {
      ScreenShareSignal.observe(signal, group: appGroup, observer: self) {
        _, observer, name, _, _ in
        guard let observer, let name = name?.rawValue as String? else { return }
        let bridge = Unmanaged<ScreenCaptureBridge>.fromOpaque(observer).takeUnretainedValue()
        DispatchQueue.main.async {
          bridge.sharingChanged(name.hasSuffix(ScreenShareSignal.started))
        }
      }
    }
  }

  private func sharingChanged(_ sharing: Bool) {
    if sharing && !wanted {
      if let appGroup {
        ScreenShareSignal.post(ScreenShareSignal.stop, group: appGroup)
      }
      return
    }
    isSharing = sharing
    flutterApi?.onSharingChanged(sharing: sharing) { _ in }
  }

  func start(completion: @escaping (Result<PlatformScreenCaptureStart, Error>) -> Void) {
    guard frameURL != nil, let bundleId = Bundle.main.bundleIdentifier else {
      completion(.success(.denied))
      return
    }
    // iOS only starts a broadcast from its own picker button.
    let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
    picker.preferredExtension = bundleId + ".ScreenShareExtension"
    picker.showsMicrophoneButton = false
    self.picker = picker
    guard let button = picker.subviews.compactMap({ $0 as? UIButton }).first else {
      completion(.success(.denied))
      return
    }
    wanted = true
    button.sendActions(for: .touchUpInside)
    completion(.success(.awaitingUser))
  }

  func stop() throws {
    wanted = false
    isSharing = false
    if let appGroup {
      ScreenShareSignal.post(ScreenShareSignal.stop, group: appGroup)
    }
    if let frameURL {
      try? FileManager.default.removeItem(at: frameURL)
    }
  }

  func latestFrame(completion: @escaping (Result<FlutterStandardTypedData?, Error>) -> Void) {
    guard isSharing, let frameURL, let data = try? Data(contentsOf: frameURL) else {
      completion(.success(nil))
      return
    }
    completion(.success(FlutterStandardTypedData(bytes: data)))
  }
}
