import Foundation

/// The top-level sections of the dashboard, in display order.
public enum FeedSection: String, CaseIterable, Identifiable, Sendable, Codable {
    case briefing
    case alerts
    case markets
    case techCyber
    case ai
    case world

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .briefing: "AI Briefing"
        case .markets: "Markets"
        case .alerts: "Alerts"
        case .techCyber: "Tech & Cyber"
        case .ai: "AI"
        case .world: "World"
        }
    }

    /// SF Symbol name used for the section header.
    public var symbol: String {
        switch self {
        case .briefing: "sparkles"
        case .markets: "chart.line.uptrend.xyaxis"
        case .alerts: "exclamationmark.triangle"
        case .techCyber: "lock.shield"
        case .ai: "brain"
        case .world: "globe"
        }
    }
}
