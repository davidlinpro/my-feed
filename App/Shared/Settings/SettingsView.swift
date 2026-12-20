import SwiftUI
import FeedKit
#if os(macOS)
import ServiceManagement
#endif

/// App settings: tabs on the Mac, one scrolling list on iPhone.
struct SettingsView: View {
    var body: some View {
        #if os(macOS)
        TabView {
            Tab("General", systemImage: "gearshape") { Form { GeneralSettings(); AboutSettings() }.formStyle(.grouped) }
            Tab("Alerts", systemImage: "exclamationmark.triangle") {
                Form { LocationSettings(); AlertSettings() }.formStyle(.grouped)
            }
            Tab("News", systemImage: "newspaper") { Form { NewsSettings() }.formStyle(.grouped) }
            Tab("AI Briefing", systemImage: "sparkles") { Form { BriefingSettings() }.formStyle(.grouped) }
        }
        .frame(width: 500, height: 560)
        #else
        Form {
            BriefingSettings()
            LocationSettings()
            AlertSettings()
            NewsSettings()
            GeneralSettings()
            AboutSettings()
        }
        .navigationTitle("Settings")
        #endif
    }
}

// MARK: - About

private struct AboutSettings: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        Section("About") {
            LabeledContent("Version", value: version)
            Link("Privacy Policy", destination: URL(string: "https://davidlinpro.github.io/my-feed/privacy.html")!)
            Link("Help & Support", destination: URL(string: "https://davidlinpro.github.io/my-feed/")!)
        }
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Section {
            ForEach(FeedSection.allCases) { section in
                Toggle(isOn: Binding(
                    get: { !settings.value.hiddenSections.contains(section) },
                    set: { show in
                        if show { settings.value.hiddenSections.remove(section) }
                        else { settings.value.hiddenSections.insert(section) }
                    })) {
                    Label(section.title, systemImage: section.symbol)
                }
            }
        } header: {
            Text("Sections")
        } footer: {
            Text("The AI Briefing also needs a Claude API key.")
        }

        Section("Updates") {
            Picker("Refresh news", selection: $settings.value.refresh) {
                ForEach(RefreshInterval.allCases) { Text($0.label).tag($0) }
            }
            Text("Markets refresh at least every \(minutes(settings.value.refresh.markets)) minutes and alerts at least every \(minutes(settings.value.refresh.alerts)) minutes.")
                .font(.caption).foregroundStyle(.secondary)
            #if os(macOS)
            LaunchAtLoginToggle()
            #endif
        }
    }

    private func minutes(_ d: Duration) -> Int { Int(d.components.seconds / 60) }
}

#if os(macOS)
private struct LaunchAtLoginToggle: View {
    @State private var enabled = SMAppService.mainApp.status == .enabled
    @State private var error: String?

    var body: some View {
        Toggle("Open My Top Feed when you log in", isOn: Binding(get: { enabled }, set: set))
        if let error {
            Text(error).font(.caption).foregroundStyle(.orange)
        }
    }

    private func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            error = nil
        } catch {
            self.error = "Couldn't change this: \(error.localizedDescription)"
        }
        enabled = SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval {
            error = "Allow My Top Feed in System Settings → General → Login Items."
        }
    }
}
#endif

// MARK: - Location

private struct LocationSettings: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    private var location: LocationService { model.location }

    var body: some View {
        Section {
            LabeledContent("Showing alerts near") {
                switch location.status {
                case .locating: ProgressView().controlSize(.small)
                default: Text(location.place?.name ?? "Unknown").foregroundStyle(.secondary)
                }
            }
            Picker("Location", selection: Binding(
                get: { location.mode },
                set: { mode in if mode == .automatic { Task { await location.locate() } } })) {
                Text("Use my location").tag(LocationService.Mode.automatic)
                Text("A place I choose").tag(LocationService.Mode.manual)
            }
            HStack {
                TextField("City or ZIP code", text: $query)
                    .onSubmit(setManual)
                    .autocorrectionDisabled()
                Button("Set", action: setManual)
                    .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            switch location.status {
            case .denied:
                Text("Location access is off. Turn it on in System Settings → Privacy & Security → Location Services, or enter a place above.")
                    .font(.caption).foregroundStyle(.orange)
            case .failed(let message):
                Text(message).font(.caption).foregroundStyle(.orange)
            default:
                EmptyView()
            }
        } header: {
            Text("Location")
        }
    }

    private func setManual() {
        let q = query
        query = ""
        Task { await location.setManual(q) }
    }
}

// MARK: - Alerts

private struct AlertSettings: View {
    @Environment(AppModel.self) private var model
    @State private var testMessage: String?
    @State private var sendingTest = false

    var body: some View {
        @Bindable var settings = model.settings
        Section {
            Picker("Near me means within", selection: $settings.value.thresholds.nearbyRadiusMiles) {
                ForEach([100.0, 200, 300, 500], id: \.self) { Text("\(Int($0)) miles").tag($0) }
            }
            magnitude("List earthquakes near me from", $settings.value.thresholds.nearbyShowMagnitude, 2.5...5.0)
            magnitude("Notify me about quakes near me from", $settings.value.thresholds.nearbyNotifyMagnitude, 3.5...6.5)
            magnitude("List quakes worldwide from", $settings.value.thresholds.globalShowMagnitude, 5.0...7.0)
            magnitude("Notify me about quakes worldwide from", $settings.value.thresholds.globalNotifyMagnitude, 6.0...8.0)
            Picker("Weather notifications", selection: $settings.value.thresholds.weatherNotifySeverity) {
                Text("Moderate and above").tag(HazardSeverity.moderate)
                Text("Severe and above").tag(HazardSeverity.severe)
                Text("Extreme only").tag(HazardSeverity.extreme)
            }
            Button("Reset to Defaults") { settings.value.thresholds = AlertThresholds() }
                .disabled(settings.value.thresholds == AlertThresholds())
        } header: {
            Text("Alerts")
        } footer: {
            Text("Weather alerts come from the US National Weather Service, so they're only available in the US.")
        }

        Section {
            HStack {
                Button("Send Test Notification") {
                    sendingTest = true
                    Task {
                        testMessage = await AlertNotifier.sendTest() ?? "Sent. It should appear in a couple of seconds."
                        sendingTest = false
                    }
                }
                .disabled(sendingTest)
                if sendingTest { ProgressView().controlSize(.small) }
            }
            if let testMessage {
                Text(testMessage).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func magnitude(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        Stepper(value: value, in: range, step: 0.5) {
            LabeledContent(title) {
                Text("M\(value.wrappedValue.formatted(.number.precision(.fractionLength(1))))").monospacedDigit()
            }
        }
    }
}

// MARK: - News

private struct NewsSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Section {
            Toggle("Hide sports and entertainment", isOn: $settings.value.hideSportsAndEntertainment)
        } header: {
            Text("World News")
        } footer: {
            Text("AP and BBC Top Stories mix in sports and celebrity news. This hides most of it.")
        }

        ForEach([NewsCategory.world, .techCyber, .ai], id: \.self) { category in
            Section(Self.title(category)) {
                ForEach(SettingsStore.outletNames.filter { $0.category == category }, id: \.name) { outlet in
                    Toggle(outlet.name, isOn: Binding(
                        get: { !settings.value.disabledSources.contains(outlet.name) },
                        set: { on in
                            if on { settings.value.disabledSources.remove(outlet.name) }
                            else { settings.value.disabledSources.insert(outlet.name) }
                        }))
                }
            }
        }
    }

    private static func title(_ c: NewsCategory) -> String {
        switch c {
        case .world: "World Sources"
        case .techCyber: "Tech & Cyber Sources"
        case .ai: "AI Sources"
        }
    }
}

// MARK: - AI Briefing

private struct BriefingSettings: View {
    @Environment(AppModel.self) private var model
    @State private var keyDraft = ""
    @State private var keyError: String?

    private var briefing: BriefingStore { model.briefing }

    var body: some View {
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
            Without a key, My Top Feed shows no AI briefing. Your key is stored only in this device's Keychain. \
            To write the briefing, My Top Feed sends today's headlines, market moves, alerts and your city name \
            to Anthropic; usage is billed to your Anthropic account. The briefing is rewritten at most every \
            2 hours, and only when the news has changed.
            """)
        }
    }

    private func saveKey() {
        // Keep what the user typed if saving failed, and say why.
        keyError = briefing.setAPIKey(keyDraft)
        guard keyError == nil else { return }
        keyDraft = ""
        Task { await model.regenerateBriefing(onlyIfMissing: true) }
    }
}
