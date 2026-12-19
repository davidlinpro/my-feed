import Foundation

/// Recognizes sports and entertainment stories, which general news feeds mix in.
/// Deliberately conservative: it uses link sections and unambiguous terms, so real news
/// that merely mentions a team or a film is rarely hidden.
public enum TopicFilter {
    private static let caseSensitive = #"\b(NFL|NBA|WNBA|MLB|NHL|MLS|NCAA|CFP|FIFA|UEFA|PGA|LPGA|ATP|WTA|NASCAR|F1|QB)\b"#
    private static let caseInsensitive = #"(?i)\b(super bowl|world cup|premier league|champions league|olympics?|quarterbacks?|touchdowns?|playoffs?|midfielder|striker|goalkeeper|grand slam|wimbledon|home runs?|major league baseball|national team coach|formula one|oscars?|oscar-nominated|grammys?|emmys?|golden globes?|box office|albums?|best songs|premieres?|film festival|red carpet)\b"#

    public static func isSportsOrEntertainment(_ article: Article) -> Bool {
        let path = article.link.path().lowercased()
        if path.hasPrefix("/sport/") || path.hasPrefix("/sports/") || path.contains("/entertainment") {
            return true
        }
        let title = article.title
        return title.range(of: caseSensitive, options: .regularExpression) != nil
            || title.range(of: caseInsensitive, options: .regularExpression) != nil
    }
}

/// Applies the user's display settings to already-deduplicated stories.
public enum StoryFilter {
    public static func apply(_ stories: [NewsCategory: [Story]], settings: FeedSettings) -> [NewsCategory: [Story]] {
        var result: [NewsCategory: [Story]] = [:]
        for (category, list) in stories {
            result[category] = list.compactMap { story in
                // Drop reports from disabled outlets; if the shown one is disabled, promote the next.
                let kept = story.allArticles.filter { !settings.disabledSources.contains($0.sourceName) }
                guard let primary = kept.first else { return nil }
                if category == .world, settings.hideSportsAndEntertainment,
                   kept.contains(where: TopicFilter.isSportsOrEntertainment) {
                    return nil
                }
                return Story(primary: primary, duplicates: Array(kept.dropFirst()))
            }
        }
        return result
    }
}
