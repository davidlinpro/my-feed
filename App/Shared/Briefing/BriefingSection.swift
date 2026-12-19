import SwiftUI
import FeedKit

/// The AI-written summary at the top of the dashboard.
struct BriefingSection: View {
    @Environment(AppModel.self) private var model
    private var store: BriefingStore { model.briefing }

    var body: some View {
        if let briefing = store.briefing {
            VStack(alignment: .leading, spacing: 10) {
                Text(briefing.headline)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(briefing.points, id: \.self) { point in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: symbol(for: point.topic))
                            .foregroundStyle(color(for: point.topic))
                            .frame(width: 18)
                            .accessibilityHidden(true)
                        Text(point.text)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                footer(briefing)
            }
            .padding(.vertical, 4)
        } else if store.isGenerating {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Writing today's briefing…").foregroundStyle(.secondary)
            }
        }

        if let error = store.errorMessage {
            Label(error, systemImage: "exclamationmark.circle")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    private func footer(_ briefing: Briefing) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text("\(displayName(briefing.model)) · \(briefing.generatedAt.formatted(date: .omitted, time: .shortened))")
                Spacer()
                if store.isGenerating {
                    ProgressView().controlSize(.mini)
                } else {
                    Button {
                        Task { await model.regenerateBriefing() }
                    } label: {
                        Label("Regenerate", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(.borderless)
                }
            }
            Text("AI-generated summary of the feeds below. It may contain mistakes and isn't financial advice.")
                .foregroundStyle(.tertiary)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    private func displayName(_ id: String) -> String {
        BriefingModel(rawValue: id)?.displayName ?? id
    }

    private func symbol(for topic: String) -> String {
        switch topic {
        case "alerts": FeedSection.alerts.symbol
        case "markets": FeedSection.markets.symbol
        case "tech": FeedSection.techCyber.symbol
        case "ai": FeedSection.ai.symbol
        default: FeedSection.world.symbol
        }
    }

    private func color(for topic: String) -> Color {
        switch topic {
        case "alerts": .orange
        case "markets": .green
        case "tech": .blue
        case "ai": .purple
        default: .teal
        }
    }
}
