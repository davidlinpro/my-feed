import SwiftUI
import FeedKit

/// "Near you" and "Worldwide" hazard alerts, plus the location control.
struct AlertsSection: View {
    @Environment(AppModel.self) private var model
    @State private var editingLocation = false
    @State private var query = ""
    @State private var showAllGlobal = false

    private var alerts: AlertStore { model.alerts }
    private var location: LocationService { model.location }

    var body: some View {
        locationRow

        if editingLocation || (location.place == nil && location.status == .denied) {
            manualEntry
        }

        // Results computed for a previous location are hidden until fresh ones arrive.
        let current = alerts.resultPlace == location.place

        if location.place != nil {
            if !current {
                ProgressView().frame(maxWidth: .infinity)
            } else if alerts.nearby.isEmpty {
                Label("No alerts near you", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.subheadline)
            } else {
                ForEach(alerts.nearby) { AlertRow(alert: $0) }
            }
        }

        if !current {
            EmptyView()
        } else if !alerts.global.isEmpty {
            Text("Worldwide")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            let shown = showAllGlobal ? alerts.global : Array(alerts.global.prefix(3))
            ForEach(shown) { AlertRow(alert: $0) }
            if alerts.global.count > 3 {
                Button(showAllGlobal ? "Show less" : "Show \(alerts.global.count - 3) more") {
                    withAnimation { showAllGlobal.toggle() }
                }
                .font(.caption)
            }
        } else if alerts.lastUpdated != nil {
            Text("No major disasters worldwide right now.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        if !alerts.failedSources.isEmpty {
            Text("Couldn't load: \(alerts.failedSources.joined(separator: ", "))")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var locationRow: some View {
        HStack(spacing: 6) {
            Image(systemName: location.mode == .automatic ? "location.fill" : "mappin.and.ellipse")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            switch (location.place, location.status) {
            case (_, .locating):
                Text("Finding your location…").foregroundStyle(.secondary)
                ProgressView().controlSize(.small)
            case (let place?, _):
                Text("Near \(place.name)")
            case (nil, .denied):
                Text("Location access is off").foregroundStyle(.secondary)
            case (nil, _):
                Button("Use My Location") { Task { await location.locate() } }
            }
            Spacer()
            Menu {
                Button("Use My Location", systemImage: "location") { Task { await location.locate() } }
                Button("Enter City or ZIP…", systemImage: "keyboard") { editingLocation = true }
            } label: {
                Text("Change").font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .font(.subheadline)
        if case .failed(let message) = location.status {
            Text(message).font(.caption).foregroundStyle(.orange)
        }
    }

    private var manualEntry: some View {
        HStack {
            TextField("City or ZIP code", text: $query)
                .textFieldStyle(.roundedBorder)
                .onSubmit(submit)
                #if os(iOS)
                .textContentType(.postalCode)
                #endif
            Button("Set", action: submit)
                .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func submit() {
        let q = query
        Task {
            await location.setManual(q)
            if location.status == .idle {
                editingLocation = false
                query = ""
            }
        }
    }
}

/// One hazard: icon colored by severity, title, place, distance and time.
struct AlertRow: View {
    let alert: HazardAlert
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var iconWidth = 22.0

    private var color: Color {
        switch alert.severity {
        case .extreme: .red
        case .severe: .orange
        case .moderate: .yellow
        case .minor: .secondary
        }
    }

    /// Severity is shown only by color on screen, so VoiceOver says it out loud.
    private var spokenTitle: String {
        let level = switch alert.severity {
        case .extreme: "Extreme"
        case .severe: "Severe"
        case .moderate: "Moderate"
        case .minor: "Minor"
        }
        return "\(level): \(alert.title)"
    }

    private var spokenDetail: String {
        var parts: [String] = []
        if !alert.detail.isEmpty { parts.append(alert.detail) }
        if let miles = alert.distanceMiles { parts.append("\(Int(miles.rounded()).formatted()) miles away") }
        parts.append(alert.time.formatted(.relative(presentation: .named)))
        if let expires = alert.expires {
            parts.append("until \(expires.formatted(date: .abbreviated, time: .shortened))")
        }
        parts.append("from \(alert.source)")
        return parts.joined(separator: ", ")
    }

    /// "62 mi away · 6 hr. ago · USGS" as one Text, so large sizes wrap like a sentence.
    private var metaLine: Text {
        var line = Text("")
        if let miles = alert.distanceMiles {
            line = Text("\(Int(miles.rounded()).formatted()) mi away · ")
        }
        line = line + Text(alert.time, format: .relative(presentation: .named, unitsStyle: .abbreviated))
        if let expires = alert.expires {
            line = line + Text(" · until \(expires.formatted(date: .abbreviated, time: .shortened))")
        }
        return line + Text(" · \(alert.source)")
    }

    var body: some View {
        let row = HStack(alignment: .top, spacing: 10) {
            Image(systemName: alert.kind.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                if !alert.detail.isEmpty {
                    Text(alert.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                metaLine
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            }
        }
        .padding(.vertical, 2)
        .contentShape(.rect)

        if let url = alert.url {
            Link(destination: url) { row }
                .buttonStyle(.plain)
                .accessibilityLabel(spokenTitle)
                .accessibilityValue(spokenDetail)
        } else {
            row
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenTitle)
                .accessibilityValue(spokenDetail)
        }
    }
}
