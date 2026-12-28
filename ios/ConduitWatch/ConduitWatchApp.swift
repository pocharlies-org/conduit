import SwiftUI

@main
struct ConduitWatchApp: App {
  @StateObject private var model = WatchModel()

  var body: some Scene {
    WindowGroup {
      AskView().environmentObject(model)
    }
  }
}

struct AskView: View {
  @EnvironmentObject private var model: WatchModel

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .navigationTitle("openChat")
    }
  }

  @ViewBuilder private var content: some View {
    switch model.link {
    case .signedOut:
      if let failure = model.failure {
        Text(failure.message)
      } else {
        Text("Open openChat on your iPhone and sign in.")
      }
    case .unsupported:
      Text("Your server is not supported on Apple Watch.")
    case .ready:
      // The system input sheet: dictation, scribble or keyboard.
      TextFieldLink(prompt: Text("Your question")) {
        Label("Ask", systemImage: "mic.fill")
      } onSubmit: { question in
        model.ask(question)
      }
      .buttonStyle(.borderedProminent)
      .disabled(model.isAsking)

      if !model.question.isEmpty {
        Text(model.question).font(.footnote).foregroundStyle(.secondary)
      }
      if model.isAsking {
        ProgressView().frame(maxWidth: .infinity)
      } else if let failure = model.failure {
        Text(failure.message).foregroundStyle(.red)
      } else {
        Text(model.answer)
      }
    }
  }
}
