import SwiftUI
import FeedKit

/// App settings. Stage 5: the AI briefing (API key + model). More arrives in Stage 7.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var keyDraft = ""
    @State private var keyError: String?

    private var briefing: BriefingStore { model.briefing }

    var body: some View {
        Form {
            Section {
                if briefing.hasKey {
                    HStack {
                        Text("Claude API key")
                        Spacer()
                        Label("Saved in Keychain", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    }
                    Button("Remove Key", role: .destructive) { briefing.setAPIKey(nil) }
                } else {
                    SecureField("Claude API key (sk-ant-…)", text: $keyDraft)
                        .textContentType(.password)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                        .onSubmit(saveKey)
                    Button("Save Key", action: saveKey)
                        .disabled(keyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    if let keyError {
                        Label(keyError, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Link("Get an API key from the Claude Console",
                         destination: URL(string: "https://platform.claude.com/settings/keys")!)
                }

                Picker("Model", selection: Binding(get: { briefing.model }, set: { briefing.setModel($0) })) {
                    ForEach(BriefingModel.allCases) { m in
                        Text("\(m.displayName) · \(m.note)").tag(m)
                    }
                }
            } header: {
                Text("AI Briefing")
            } footer: {
                Text("""
                Without a key, My Feed shows no AI briefing. Your key is stored only in this device's Keychain. \
                To write the briefing, My Feed sends today's headlines, market moves, alerts and your city name \
                to Anthropic; usage is billed to your Anthropic account. The briefing is rewritten at most every \
                2 hours, and only when the news has changed.
                """)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
    }

    private func saveKey() {
        // Keep what the user typed if saving failed, and say why.
        keyError = briefing.setAPIKey(keyDraft)
        guard keyError == nil else { return }
        keyDraft = ""
        Task { await model.regenerateBriefing(onlyIfMissing: true) }
    }
}
