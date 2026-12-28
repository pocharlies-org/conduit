import Foundation

/// What the app and the broadcast extension say to each other: Darwin
/// notifications scoped to the app group, and one frame file in it.
enum ScreenShareSignal {
  static let started = "screenshare.started"
  static let finished = "screenshare.finished"
  static let stop = "screenshare.stop"
  static let frameFile = "screenshare-frame.jpg"

  static func post(_ signal: String, group: String) {
    CFNotificationCenterPostNotification(
      CFNotificationCenterGetDarwinNotifyCenter(),
      CFNotificationName("\(group).\(signal)" as CFString), nil, nil, true)
  }

  static func observe(
    _ signal: String, group: String, observer: AnyObject, callback: CFNotificationCallback
  ) {
    let center = CFNotificationCenterGetDarwinNotifyCenter()
    let pointer = Unmanaged.passUnretained(observer).toOpaque()
    let name = "\(group).\(signal)" as CFString
    // A second attach replaces the first registration.
    CFNotificationCenterRemoveObserver(center, pointer, CFNotificationName(name), nil)
    CFNotificationCenterAddObserver(center, pointer, callback, name, nil, .deliverImmediately)
  }
}
