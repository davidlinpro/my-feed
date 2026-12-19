import FeedKit

/// Build-specific choices. Debug builds (your own, run from Xcode) define PERSONAL_FEEDS;
/// Release builds for TestFlight and the App Store don't.
enum AppEdition {
    #if PERSONAL_FEEDS
    static let sources = NewsSource.catalog(.personal)
    #else
    static let sources = NewsSource.catalog(.appStore)
    #endif
}
