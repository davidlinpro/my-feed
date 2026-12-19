import SwiftUI
import FeedKit

/// The main dashboard.
struct DashboardView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            ForEach(FeedSection.allCases) { section in
                Section {
                    content(for: section)
                } header: {
                    Label(section.title, systemImage: section.symbol)
                }
            }
        }
        .refreshable { await model.refreshAll() }
        #if os(macOS)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button {
                    Task { await model.refreshAll() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r")
                .disabled(model.markets.isLoading || model.news.isLoading || model.alerts.isLoading)
                if let updated = model.news.lastUpdated {
                    Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .padding(10)
            .background(.bar)
        }
        #endif
    }

    @ViewBuilder
    private func content(for section: FeedSection) -> some View {
        switch section {
        case .markets:
            MarketsSection(store: model.markets)
        case .alerts:
            AlertsSection()
        case .techCyber:
            NewsSection(store: model.news, category: .techCyber)
        case .ai:
            NewsSection(store: model.news, category: .ai)
        case .world:
            NewsSection(store: model.news, category: .world)
        case .briefing:
            Text("Coming soon")
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    DashboardView()
        .environment(AppModel.shared)
}
