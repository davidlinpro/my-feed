import Foundation
import Observation
import FeedKit

/// Holds the latest deduplicated stories for the UI and refreshes them.
@MainActor
@Observable
final class NewsStore {
    /// Everything fetched, before the user's filters.
    private(set) var allStories: [NewsCategory: [Story]] = [:]
    /// Display filters (sports/entertainment, disabled outlets).
    var settings = FeedSettings()
    /// What the dashboard shows.
    var stories: [NewsCategory: [Story]] { StoryFilter.apply(allStories, settings: settings) }
    private(set) var failedSources: [NewsSource] = []
    private(set) var isLoading = false
    private(set) var lastUpdated: Date?

    private var service: NewsService

    init(service: NewsService = NewsService(sources: AppEdition.sources)) {
        self.service = service
    }

    var hasLoaded: Bool { lastUpdated != nil }

    func stories(for category: NewsCategory) -> [Story] { stories[category] ?? [] }

    /// Shows saved data from the last run until the first refresh finishes.
    func restore(stories: [NewsCategory: [Story]], updated: Date?) {
        guard allStories.isEmpty else { return }
        allStories = stories
        lastUpdated = updated
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let result = await service.fetch()
        let total = result.stories.values.reduce(0) { $0 + $1.count }
        // If everything failed (e.g. offline), keep showing the previous stories.
        if total == 0, hasLoaded, !result.failedSources.isEmpty { return }
        allStories = result.stories
        failedSources = result.failedSources
        lastUpdated = .now
    }

    /// Fetch only these feeds from now on (takes effect on the next refresh).
    func setSources(_ sources: [NewsSource]) {
        service = NewsService(sources: sources)
    }
}
