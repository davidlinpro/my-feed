import SwiftUI
import FeedKit

/// One headline. Tapping opens the article in the browser.
struct StoryRow: View {
    let story: Story
    @Environment(\.dynamicTypeSize) private var typeSize

    /// "Reuters" or "Reuters +2" when other outlets ran the same story.
    private var sourceLine: String {
        let others = story.alsoReportedBy.count
        return others == 0 ? story.primary.sourceName : "\(story.primary.sourceName) +\(others)"
    }

    /// "Reuters +2 · 3 hr. ago" as one Text, so large sizes wrap like a sentence.
    private var metaLine: Text {
        guard let date = story.latest else { return Text(sourceLine) }
        return Text("\(sourceLine) · ") + Text(date, format: .relative(presentation: .named, unitsStyle: .abbreviated))
    }

    var body: some View {
        Link(destination: story.primary.link) {
            VStack(alignment: .leading, spacing: 3) {
                Text(story.primary.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
                metaLine
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            }
            .padding(.vertical, 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(story.alsoReportedBy.isEmpty ? "" : "Also reported by \(story.alsoReportedBy.joined(separator: ", "))")
        .accessibilityLabel(story.primary.title)
        .accessibilityValue(spokenSource)
        .accessibilityHint("Opens the article")
    }

    /// "Reuters, also AP and BBC, 2 hours ago"
    private var spokenSource: String {
        var parts = [story.primary.sourceName]
        if !story.alsoReportedBy.isEmpty {
            parts.append("also \(story.alsoReportedBy.formatted(.list(type: .and)))")
        }
        if let date = story.latest {
            parts.append(date.formatted(.relative(presentation: .named)))
        }
        return parts.joined(separator: ", ")
    }
}
