import SwiftUI
import FeedKit

/// The main dashboard.
struct DashboardView: View {
    @State private var markets = MarketStore()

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
        .refreshable { await markets.refresh() }
        #if os(macOS)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button {
                    Task { await markets.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r")
                .disabled(markets.isLoading)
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
            MarketsSection(store: markets)
        default:
            Text("Coming soon")
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    DashboardView()
}
