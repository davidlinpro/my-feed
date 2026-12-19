import Foundation
import Observation
import FeedKit

/// Holds the latest deduplicated stories for the UI and refreshes them.
@MainActor
@Observable
final class NewsStore {
    private(set) var stories: [NewsCategory: [Story]] = [:]
    private(set) var failedSources: [NewsSource] = []
    private(set) var isLoading = false
    private(set) var lastUpdated: Date?

    private let service: NewsService

    init(service: NewsService = NewsService()) {
        self.service = service
    }

    var hasLoaded: Bool { lastUpdated != nil }

    func stories(for category: NewsCategory) -> [Story] { stories[category] ?? [] }

    /// Shows saved data from the last run until the first refresh finishes.
    func restore(stories: [NewsCategory: [Story]], updated: Date?) {
        guard self.stories.isEmpty else { return }
        self.stories = stories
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
        stories = result.stories
        failedSources = result.failedSources
        lastUpdated = .now
    }

    func refreshPeriodically(every interval: Duration = .seconds(900)) async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: interval)
        }
    }
}
