import SwiftUI
import FeedKit

/// The headlines for one category, collapsed to a few rows with "Show more".
struct NewsSection: View {
    let store: NewsStore
    let category: NewsCategory
    var collapsedCount = 5

    @State private var expanded = false

    var body: some View {
        let stories = store.stories(for: category)
        if stories.isEmpty {
            if store.hasLoaded {
                Text("No stories right now.")
                    .foregroundStyle(.secondary)
            } else {
                HStack { Spacer(); ProgressView(); Spacer() }
                    .padding(.vertical, 12)
            }
        } else {
            ForEach(expanded ? stories : Array(stories.prefix(collapsedCount))) { story in
                StoryRow(story: story)
            }
            if stories.count > collapsedCount {
                Button(expanded ? "Show less" : "Show \(stories.count - collapsedCount) more") {
                    withAnimation { expanded.toggle() }
                }
                .font(.caption)
            }
            let failed = store.failedSources.filter { $0.category == category }
            if !failed.isEmpty {
                Text("Couldn't load: \(failed.map(\.name).joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
}
