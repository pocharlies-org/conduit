import CoreImage
import ImageIO
import ReplayKit

/// Keeps the last frame of the screen in the app group, for the voice call to
/// attach to the next turn. Nothing else is stored, and audio is ignored.
class SampleHandler: RPBroadcastSampleHandler {
  private let context = CIContext(options: [.cacheIntermediates: false])
  private var lastWrite = Date.distantPast
  private let appGroup = Bundle.main.object(forInfoDictionaryKey: "AppGroupId") as? String

  private var frameURL: URL? {
    guard let appGroup else { return nil }
    return FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
      .appendingPathComponent(ScreenShareSignal.frameFile)
  }

  override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
    guard let appGroup else { return }
    // A frame a killed extension left behind is not this broadcast's screen.
    if let frameURL {
      try? FileManager.default.removeItem(at: frameURL)
    }
    ScreenShareSignal.observe(ScreenShareSignal.stop, group: appGroup, observer: self) {
      _, observer, _, _, _ in
      guard let observer else { return }
      Unmanaged<SampleHandler>.fromOpaque(observer).takeUnretainedValue().end()
    }
    ScreenShareSignal.post(ScreenShareSignal.started, group: appGroup)
  }

  private func end() {
    // ReplayKit only lets an extension end a broadcast as an error.
    let message = NSLocalizedString("Screen sharing ended.", comment: "")
    finishBroadcastWithError(
      NSError(domain: "ScreenShare", code: 0, userInfo: [NSLocalizedFailureReasonErrorKey: message]))
  }

  override func broadcastFinished() {
    if let frameURL {
      try? FileManager.default.removeItem(at: frameURL)
    }
    if let appGroup {
      ScreenShareSignal.post(ScreenShareSignal.finished, group: appGroup)
    }
    CFNotificationCenterRemoveEveryObserver(
      CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque())
  }

  override func processSampleBuffer(
    _ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType
  ) {
    guard sampleBufferType == .video, Date().timeIntervalSince(lastWrite) >= 0.3,
      let pixels = CMSampleBufferGetImageBuffer(sampleBuffer), let frameURL
    else { return }
    lastWrite = Date()

    var image = CIImage(cvPixelBuffer: pixels)
    if let raw = CMGetAttachment(
      sampleBuffer, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil)
      as? NSNumber,
      let orientation = CGImagePropertyOrientation(rawValue: raw.uint32Value)
    {
      image = image.oriented(orientation)
    }
    // An extension has 50 MB; the model needs no more than this.
    let scale = min(1, 1280 / max(image.extent.width, image.extent.height))
    image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    let quality = CIImageRepresentationOption(
      rawValue: kCGImageDestinationLossyCompressionQuality as String)
    guard
      let jpeg = context.jpegRepresentation(
        of: image, colorSpace: CGColorSpaceCreateDeviceRGB(), options: [quality: 0.6])
    else { return }
    try? jpeg.write(to: frameURL, options: .atomic)
  }
}
