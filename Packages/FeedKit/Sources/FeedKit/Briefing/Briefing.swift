import Foundation

/// The Claude models the user can pick for the briefing.
public enum BriefingModel: String, CaseIterable, Identifiable, Codable, Sendable {
    case opus = "claude-opus-5-5"
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .opus: "Claude Opus 5.5"
        case .sonnet: "Claude Sonnet 5.5"
        case .haiku: "Claude Haiku 5.5"
        }
    }

    public var note: String {
        switch self {
        case .opus: "Best quality (default)"
        case .sonnet: "Faster, about half the cost"
        case .haiku: "Fastest and cheapest"
        }
    }

    /// Server-side refusal fallback ("default" routing) is available for Opus 5.5 and Sonnet 5.5, not Haiku 5.5.
    var supportsServerFallback: Bool { self != .haiku }
}

/// An AI-written summary of the day.
public struct Briefing: Codable, Sendable, Equatable {
    public struct Point: Codable, Sendable, Equatable, Hashable {
        /// One of: alerts, markets, tech, ai, world.
        public let topic: String
        public let text: String
    }

    public let headline: String
    public let points: [Point]
    public let generatedAt: Date
    /// The model that actually wrote it (may differ from the requested one after a refusal fallback).
    public let model: String
    /// Fingerprint of the inputs, so we only regenerate when the news actually changed.
    public let inputDigest: String
    public let inputTokens: Int
    public let outputTokens: Int
}
