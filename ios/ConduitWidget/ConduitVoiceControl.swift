import AppIntents
import SwiftUI
import WidgetKit

/// Control Center, Lock Screen and Action button control that starts a voice call.
@available(iOS 18.0, *)
struct ConduitVoiceControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "ConduitVoiceControl") {
            ControlWidgetButton(action: StartVoiceCallIntent()) {
                Label("Start Voice Call", systemImage: "waveform")
            }
        }
        .displayName("Start Voice Call")
    }
}
