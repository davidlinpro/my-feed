import SwiftUI
import FeedKit

/// One headline. Tapping opens the article in the browser.
struct StoryRow: View {
    let story: Story

    /// "Reuters" or "Reuters +2" when other outlets ran the same story.
    private var sourceLine: String {
        let others = story.alsoReportedBy.count
        return others == 0 ? story.primary.sourceName : "\(story.primary.sourceName) +\(others)"
    }

    var body: some View {
        Link(destination: story.primary.link) {
            VStack(alignment: .leading, spacing: 3) {
                Text(story.primary.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                HStack(spacing: 4) {
                    Text(sourceLine)
                    if let date = story.latest {
                        Text("·")
                        Text(date, format: .relative(presentation: .named, unitsStyle: .abbreviated))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .padding(.vertical, 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(story.alsoReportedBy.isEmpty ? "" : "Also reported by \(story.alsoReportedBy.joined(separator: ", "))")
        .accessibilityHint(story.alsoReportedBy.isEmpty ? "" : "Also reported by \(story.alsoReportedBy.joined(separator: ", "))")
    }
}
