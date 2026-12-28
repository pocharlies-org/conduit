import Foundation
import Security
import SwiftUI
import WatchConnectivity

/// What the iPhone handed over; the only thing the watch keeps.
struct Credential: Codable, Equatable {
  let url: URL
  let account: String
  let token: String
  let model: String
}

enum Link: Equatable {
  case signedOut
  case unsupported
  case ready(Credential)
}

enum AskFailure {
  case expired, network

  var message: LocalizedStringKey {
    switch self {
    case .expired: "Your session expired. Open openChat on your iPhone."
    case .network: "No answer from the server. Try again."
    }
  }
}

/// Questions, answers and credentials are never logged.
@MainActor
final class WatchModel: NSObject, ObservableObject {
  @Published private(set) var link: Link
  @Published private(set) var question = ""
  @Published private(set) var answer = ""
  @Published private(set) var failure: AskFailure?
  @Published private(set) var isAsking = false

  private var request: Task<Void, Never>?

  override init() {
    link = Keychain.load().map(Link.ready) ?? .signedOut
    super.init()
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func ask(_ text: String) {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard case .ready(let credential) = link, !text.isEmpty, !isAsking else { return }
    question = text
    answer = ""
    failure = nil
    isAsking = true
    request = Task {
      do {
        let reply = try await ChatClient.ask(text, as: credential)
        guard !Task.isCancelled else { return }
        answer = reply
      } catch {
        guard !Task.isCancelled else { return }
        if case ChatClient.Failure.unauthorized = error {
          apply(.signedOut)
          failure = .expired
        } else {
          failure = .network
        }
      }
      isAsking = false
    }
  }

  private func apply(_ next: Link) {
    if case .ready(let credential) = next {
      // A locked watch may refuse the write: the context is applied again on
      // the next activation.
      Keychain.save(credential)
    } else {
      Keychain.delete()
    }
    // Another account, or none: nothing of the previous one stays on screen.
    if account(of: next) != account(of: link) {
      request?.cancel()
      question = ""
      answer = ""
      failure = nil
      isAsking = false
    }
    link = next
  }

  private func account(of link: Link) -> String? {
    if case .ready(let credential) = link { return "\(credential.url)\n\(credential.account)" }
    return nil
  }

  private func apply(context: [String: Any]) {
    guard let status = context["status"] as? String else { return }
    switch status {
    case "ok":
      guard let url = (context["url"] as? String).flatMap(URL.init(string:)),
        url.scheme == "https",
        let account = context["account"] as? String,
        let token = context["token"] as? String,
        let model = context["model"] as? String
      else { return apply(.signedOut) }
      apply(.ready(Credential(url: url, account: account, token: token, model: model)))
    case "unsupported":
      apply(.unsupported)
    default:
      apply(.signedOut)
    }
  }
}

extension WatchModel: WCSessionDelegate {
  nonisolated func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    let context = session.receivedApplicationContext
    Task { @MainActor in self.apply(context: context) }
  }

  nonisolated func session(
    _ session: WCSession,
    didReceiveApplicationContext applicationContext: [String: Any]
  ) {
    Task { @MainActor in self.apply(context: applicationContext) }
  }
}

/// One item, on this watch only, readable only while it is unlocked.
enum Keychain {
  private static let query: [CFString: Any] = [
    kSecClass: kSecClassGenericPassword,
    kSecAttrService: "openchat.watch.credential",
    kSecAttrSynchronizable: false,
  ]

  static func load() -> Credential? {
    var request = query
    request[kSecReturnData] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess,
      let data = item as? Data
    else { return nil }
    return try? JSONDecoder().decode(Credential.self, from: data)
  }

  static func save(_ credential: Credential) {
    guard let data = try? JSONEncoder().encode(credential) else { return }
    delete()
    var item = query
    item[kSecValueData] = data
    item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    SecItemAdd(item as CFDictionary, nil)
  }

  static func delete() {
    SecItemDelete(query as CFDictionary)
  }
}
