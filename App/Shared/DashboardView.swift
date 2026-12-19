import SwiftUI
import FeedKit

/// The main dashboard. Stage 0: section placeholders only.
struct DashboardView: View {
    var body: some View {
        List {
            ForEach(FeedSection.allCases) { section in
                Section {
                    Text("Coming soon")
                        .foregroundStyle(.secondary)
                } header: {
                    Label(section.title, systemImage: section.symbol)
                }
            }
        }
        #if os(macOS)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Text("My Feed").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .padding(10)
            .background(.bar)
        }
        #endif
    }
}

#Preview {
    DashboardView()
}
