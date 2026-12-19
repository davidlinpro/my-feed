import SwiftUI

/// Today's date plus a one-line status: updating, last updated, or offline.
struct StatusHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.headline)
            statusLine
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var statusLine: some View {
        if !model.connectivity.isOnline {
            Label(offlineText, systemImage: "wifi.slash")
                .foregroundStyle(.orange)
        } else if model.isRefreshing {
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("Updating…")
            }
        } else if let updated = model.lastUpdated {
            Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
        } else {
            Text("Loading…")
        }
    }

    private var offlineText: String {
        guard let updated = model.lastUpdated else { return "You're offline" }
        return "Offline · showing \(updated.formatted(date: .omitted, time: .shortened)) update"
    }
}
