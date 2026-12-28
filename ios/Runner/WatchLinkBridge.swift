import Flutter
import Foundation
import WatchConnectivity

/// Mirrors the state Dart derives (`watchLinkContext`) into the paired watch's
/// application context. It holds a credential, so it lives in memory only and
/// is never logged.
final class WatchLinkBridge: NSObject, WatchLinkHostApi, WCSessionDelegate {
  static let shared = WatchLinkBridge()

  private var context: [String: String]?

  func attach(to host: ConduitBridgeHost) {
    WatchLinkHostApiSetup.setUp(binaryMessenger: host.messenger, api: self)
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func publish(context: [String: String]) throws {
    DispatchQueue.main.async {
      self.context = context
      self.send()
    }
  }

  private func send() {
    guard WCSession.isSupported(), let context else { return }
    let session = WCSession.default
    guard session.activationState == .activated, session.isWatchAppInstalled else { return }
    // Fails only while the watch is away; the next activation or watch state
    // change sends it again.
    try? session.updateApplicationContext(context)
  }

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    DispatchQueue.main.async { self.send() }
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    DispatchQueue.main.async { self.send() }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }
}
