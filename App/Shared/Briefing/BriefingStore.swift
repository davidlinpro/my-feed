import Foundation
import Observation
import FeedKit

/// Generates, caches and persists the AI briefing. Does nothing without an API key.
@MainActor
@Observable
final class BriefingStore {
    private(set) var briefing: Briefing?
    private(set) var isGenerating = false
    private(set) var errorMessage: String?
    private(set) var hasKey: Bool
    private(set) var model: BriefingModel

    /// Don't regenerate more often than this unless the user asks (each run is billed).
    var minimumInterval: TimeInterval = 2 * 3600

    private let defaults: UserDefaults
    /// After a non-transient failure (bad key, no credits) stop retrying until settings change.
    @ObservationIgnored private var blockedUntilSettingsChange = false

    private static let keyAccount = "anthropic-api-key"
    private static let briefingKey = "briefing.latest"
    private static let modelKey = "briefing.model"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasKey = KeychainStore.string(for: Self.keyAccount) != nil
        model = defaults.string(forKey: Self.modelKey).flatMap(BriefingModel.init) ?? .opus
        briefing = defaults.data(forKey: Self.briefingKey).flatMap { try? JSONDecoder().decode(Briefing.self, from: $0) }
    }

    // MARK: Settings

    /// Saves (or with nil, removes) the API key. Returns an error message if the Keychain refused it.
    @discardableResult
    func setAPIKey(_ key: String?) -> String? {
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try KeychainStore.set(trimmed?.isEmpty == false ? trimmed : nil, for: Self.keyAccount)
        } catch {
            hasKey = KeychainStore.string(for: Self.keyAccount) != nil
            return error.localizedDescription
        }
        hasKey = KeychainStore.string(for: Self.keyAccount) != nil
        if trimmed?.isEmpty == false, !hasKey {
            return "The key was saved but couldn't be read back from the Keychain."
        }
        blockedUntilSettingsChange = false
        errorMessage = nil
        if !hasKey {
            briefing = nil
            defaults.removeObject(forKey: Self.briefingKey)
        }
        return nil
    }

    func setModel(_ newModel: BriefingModel) {
        model = newModel
        defaults.set(newModel.rawValue, forKey: Self.modelKey)
        blockedUntilSettingsChange = false
    }

    // MARK: Generation

    /// Regenerates when there's no briefing yet, or the news changed and the last one is old enough.
    func refreshIfNeeded(_ input: BriefingInput) async {
        guard hasKey, input.isReady, !blockedUntilSettingsChange else { return }
        if let briefing {
            let age = Date.now.timeIntervalSince(briefing.generatedAt)
            guard briefing.inputDigest != input.digest, age >= minimumInterval else { return }
        }
        await generate(input)
    }

    /// User-requested regeneration, ignoring the interval.
    func generate(_ input: BriefingInput) async {
        guard hasKey, !isGenerating, let key = KeychainStore.string(for: Self.keyAccount) else { return }
        guard input.isReady else {
            errorMessage = "Waiting for news and market data…"
            return
        }
        isGenerating = true
        defer { isGenerating = false }
        do {
            let new = try await ClaudeBriefingClient(apiKey: key, model: model).briefing(for: input)
            briefing = new
            errorMessage = nil
            if let data = try? JSONEncoder().encode(new) { defaults.set(data, forKey: Self.briefingKey) }
        } catch let error as BriefingError {
            errorMessage = error.localizedDescription
            if !error.isTransient { blockedUntilSettingsChange = true }
        } catch {
            errorMessage = "Couldn't reach Claude. The briefing will retry later."
        }
    }
}
