import Foundation

/// Everything the briefing is based on. Built from the app's already-fetched data.
public struct BriefingInput: Sendable {
    public var date: Date
    public var placeName: String?
    public var quotes: [Quote]
    public var nearbyAlerts: [HazardAlert]
    public var globalAlerts: [HazardAlert]
    public var stories: [NewsCategory: [Story]]

    public init(date: Date, placeName: String?, quotes: [Quote], nearbyAlerts: [HazardAlert],
                globalAlerts: [HazardAlert], stories: [NewsCategory: [Story]]) {
        self.date = date
        self.placeName = placeName
        self.quotes = quotes
        self.nearbyAlerts = nearbyAlerts
        self.globalAlerts = globalAlerts
        self.stories = stories
    }

    /// True when there's enough to summarize.
    public var isReady: Bool {
        !quotes.isEmpty && stories.values.contains { !$0.isEmpty }
    }

    /// Changes only when the substance changes: which stories are top, which alerts exist,
    /// and market moves rounded to 0.5%. Used to skip needless (paid) regenerations.
    public var digest: String {
        var parts: [String] = []
        parts += quotes.map { "\($0.instrument.symbol):\(Int(($0.changePercent * 2).rounded()))" }
        parts += (nearbyAlerts + globalAlerts).map(\.id).sorted()
        for category in NewsCategory.allCases {
            parts += (stories[category] ?? []).prefix(5).map(\.id)
        }
        var hash: UInt64 = 0xcbf29ce484222325 // FNV-1a
        for byte in parts.joined(separator: "|").utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16)
    }
}

/// Builds the system prompt and the data message sent to Claude.
public enum BriefingPrompt {
    public static let system = """
    You write a short daily briefing for one person who wants to know what's going on today. \
    You are given today's market numbers, disaster and weather alerts, and headlines grouped by topic.

    Write:
    - headline: one sentence (under 20 words) capturing the single most important thing today.
    - points: 3 to 6 bullets, most important first. Each bullet is one or two plain sentences.

    Priorities:
    1. Anything near the user's location that affects their safety comes first. If nothing nearby is serious, \
    don't mention local alerts at all.
    2. Major world events and disasters.
    3. How markets moved: give the direction and percentages for the S&P 500, Nasdaq, gold and silver in one bullet. \
    If markets are closed, say these are the latest closing moves.
    4. Significant cyber attacks, security flaws, product launches and AI news.

    Rules:
    - Use only the facts in the data. Don't add facts, causes or predictions that aren't there.
    - When several outlets reported a story, it's likely important.
    - Neutral, plain language. No hype, no investment advice.
    - topic must be one of: alerts, markets, tech, ai, world.
    """

    public static func userMessage(for input: BriefingInput) -> String {
        var lines: [String] = []
        let date = input.date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        lines.append("Date: \(date)")
        lines.append("User's location: \(input.placeName ?? "unknown")")

        lines.append("\n## Markets")
        for q in input.quotes {
            let pct = q.changePercent.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always()))
            let state = q.state == .open ? "open" : "closed"
            lines.append("- \(q.instrument.name): \(q.price.formatted(.number.precision(.fractionLength(2)))) (\(pct)% today, market \(state))")
        }

        lines.append("\n## Alerts near the user (within 300 miles)")
        if input.nearbyAlerts.isEmpty { lines.append("- none") }
        for a in input.nearbyAlerts.prefix(8) { lines.append("- " + describe(a)) }

        lines.append("\n## Major alerts worldwide")
        if input.globalAlerts.isEmpty { lines.append("- none") }
        for a in input.globalAlerts.prefix(8) { lines.append("- " + describe(a)) }

        let sections: [(NewsCategory, String)] = [(.world, "World news"), (.techCyber, "Tech & cyber"), (.ai, "AI")]
        for (category, title) in sections {
            lines.append("\n## \(title)")
            for story in (input.stories[category] ?? []).prefix(10) {
                var line = "- \(story.primary.title) [\(story.primary.sourceName)"
                if !story.alsoReportedBy.isEmpty { line += "; also \(story.alsoReportedBy.joined(separator: ", "))" }
                line += "]"
                let summary = story.primary.summary.prefix(200)
                if !summary.isEmpty { line += ": \(summary)" }
                lines.append(line)
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func describe(_ a: HazardAlert) -> String {
        var s = a.title
        if !a.detail.isEmpty { s += ", \(a.detail)" }
        if let miles = a.distanceMiles { s += ", \(Int(miles.rounded())) miles away" }
        s += ", \(a.time.formatted(.relative(presentation: .named)))"
        return s
    }

    /// JSON schema for structured output.
    static var schema: [String: Any] { [
        "type": "object",
        "additionalProperties": false,
        "required": ["headline", "points"],
        "properties": [
            "headline": ["type": "string"],
            "points": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["topic", "text"],
                    "properties": [
                        "topic": ["type": "string", "enum": ["alerts", "markets", "tech", "ai", "world"]],
                        "text": ["type": "string"],
                    ],
                ],
            ],
        ],
    ] }
}
