import SwiftUI
import FeedKit

/// The main dashboard.
struct DashboardView: View {
    @State private var markets = MarketStore()
    @State private var news = NewsStore()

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
        .task { await markets.refreshPeriodically() }
        .task { await news.refreshPeriodically() }
        .refreshable { await refreshAll() }
        #if os(macOS)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button {
                    Task { await refreshAll() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r")
                .disabled(markets.isLoading || news.isLoading)
                if let updated = news.lastUpdated {
                    Text("News \(updated.formatted(date: .omitted, time: .shortened))")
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

    private func refreshAll() async {
        async let m: Void = markets.refresh()
        async let n: Void = news.refresh()
        _ = await (m, n)
    }

    @ViewBuilder
    private func content(for section: FeedSection) -> some View {
        switch section {
        case .markets:
            MarketsSection(store: markets)
        case .techCyber:
            NewsSection(store: news, category: .techCyber)
        case .ai:
            NewsSection(store: news, category: .ai)
        case .world:
            NewsSection(store: news, category: .world)
        default:
            Text("Coming soon")
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    DashboardView()
}
