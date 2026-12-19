import SwiftUI
import FeedKit

extension EnvironmentValues {
    /// True when the dashboard is shown in the Mac's full window rather than the menu bar panel.
    @Entry var dashboardInWindow = false
}

/// The main dashboard.
struct DashboardView: View {
    @Environment(AppModel.self) private var model
    @State private var showSettings = false
    #if os(iOS)
    @Environment(\.openURL) private var openURL
    #endif

    /// The AI Briefing appears only when the user has added a Claude API key.
    private var sections: [FeedSection] {
        FeedSection.allCases.filter { $0 != .briefing || model.briefing.hasKey }
    }

    var body: some View {
        List {
            #if os(iOS)
            Section { StatusHeader() }
            #endif
            ForEach(sections) { section in
                Section {
                    content(for: section)
                } header: {
                    Label(section.title, systemImage: section.symbol)
                }
            }
        }
        .refreshable { await model.refreshAll() }
        #if os(iOS)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Settings")
            }
        }
        .onOpenURL { url in
            // Widget taps: myfeed://article?url=… opens the story; myfeed://dashboard just opens the app.
            if case .article(let target) = DeepLink(url) { openURL(target) }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showSettings = false } }
                    }
            }
        }
        #endif
        #if os(macOS)
        .safeAreaInset(edge: .top, spacing: 0) { MacToolbar() }
        // Solid background: the menu bar panel is translucent by default, which makes text hard to read.
        .scrollContentBackground(.hidden)
        .background(Color(nsColor: .windowBackgroundColor))
        #endif
    }

    @ViewBuilder
    private func content(for section: FeedSection) -> some View {
        switch section {
        case .alerts:
            AlertsSection()
        case .markets:
            MarketsSection(store: model.markets)
        case .techCyber:
            NewsSection(store: model.news, category: .techCyber)
        case .ai:
            NewsSection(store: model.news, category: .ai)
        case .world:
            NewsSection(store: model.news, category: .world)
        case .briefing:
            BriefingSection()
        }
    }
}

#if os(macOS)
/// Top bar of the Mac panel/window: date + status, refresh, open in window, and a menu.
private struct MacToolbar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dashboardInWindow) private var inWindow
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            StatusHeader()
            Button {
                Task { await model.refreshAll() }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .keyboardShortcut("r")
            .disabled(model.isRefreshing)
            .help("Refresh (⌘R)")

            if !inWindow {
                Button {
                    openWindow(id: MyFeedApp.windowID)
                    NSApp.activate()
                } label: {
                    Image(systemName: "macwindow")
                }
                .help("Open in a window")
            }

            Menu {
                Button("Settings…") {
                    openSettings()
                    NSApp.activate()
                }
                .keyboardShortcut(",")
                Divider()
                Button("Quit My Feed") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) { Divider() }
    }
}
#endif

#Preview {
    DashboardView()
        .environment(AppModel.shared)
}
