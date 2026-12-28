import Foundation

/// One question, one `POST /api/chat/completions` without streaming.
enum ChatClient {
  enum Failure: Error {
    case unauthorized, server
  }

  private struct Reply: Decodable {
    struct Choice: Decodable {
      struct Message: Decodable { let content: String }
      let message: Message
    }
    let choices: [Choice]
  }

  /// A redirect would carry the question, and maybe the token, elsewhere.
  private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
      _ session: URLSession,
      task: URLSessionTask,
      willPerformHTTPRedirection response: HTTPURLResponse,
      newRequest request: URLRequest
    ) async -> URLRequest? { nil }
  }

  private static let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.urlCache = nil
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.timeoutIntervalForRequest = 90
    return URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
  }()

  static func ask(_ question: String, as credential: Credential) async throws -> String {
    var request = URLRequest(url: credential.url.appending(path: "api/chat/completions"))
    request.httpMethod = "POST"
    request.setValue("Bearer \(credential.token)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONSerialization.data(withJSONObject: [
      "model": credential.model,
      "stream": false,
      "messages": [["role": "user", "content": question]],
    ])
    let (data, response) = try await session.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode
    if status == 401 { throw Failure.unauthorized }
    guard status == 200,
      let content = try JSONDecoder().decode(Reply.self, from: data).choices.first?.message.content
    else { throw Failure.server }
    return content
  }
}
