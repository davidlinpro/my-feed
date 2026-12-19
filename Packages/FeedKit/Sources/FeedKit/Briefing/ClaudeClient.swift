import Foundation

/// Calls the Claude Messages API over HTTPS (Swift has no official Anthropic SDK).
public struct ClaudeBriefingClient: Sendable {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2026-10-21"
    static let fallbackBeta = "server-side-fallback-2026-07-01"

    private let apiKey: String
    private let model: BriefingModel
    private let session: URLSession

    public init(apiKey: String, model: BriefingModel = .opus, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
    }

    public func briefing(for input: BriefingInput, now: Date = .now) async throws -> Briefing {
        let request = try Self.makeRequest(apiKey: apiKey, model: model, input: input)
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 200
        return try Self.parse(data, status: status, digest: input.digest, now: now)
    }

    static func makeRequest(apiKey: String, model: BriefingModel, input: BriefingInput) throws -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")

        var body: [String: Any] = [
            "model": model.rawValue,
            "max_tokens": 16000,
            "system": BriefingPrompt.system,
            "messages": [["role": "user", "content": BriefingPrompt.userMessage(for: input)]],
            "output_config": [
                "effort": "medium",
                "format": ["type": "json_schema", "schema": BriefingPrompt.schema],
            ],
        ]
        if model.supportsServerFallback {
            // If a safety classifier declines, the API re-runs the request on a suitable model.
            request.setValue(fallbackBeta, forHTTPHeaderField: "anthropic-beta")
            body["fallbacks"] = "default"
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        return request
    }

    static func parse(_ data: Data, status: Int, digest: String, now: Date) throws -> Briefing {
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error.message
            throw BriefingError.http(status: status, message: message)
        }
        let response = try JSONDecoder().decode(MessageResponse.self, from: data)
        switch response.stop_reason {
        case "refusal": throw BriefingError.refused
        case "max_tokens": throw BriefingError.truncated
        default: break
        }
        // Content may include thinking/fallback blocks; the answer is in the text blocks.
        let text = response.content.filter { $0.type == "text" }.compactMap(\.text).joined()
        guard let json = text.data(using: .utf8),
              let body = try? JSONDecoder().decode(Body.self, from: json),
              !body.headline.isEmpty, !body.points.isEmpty
        else { throw BriefingError.unreadable }

        return Briefing(headline: body.headline, points: body.points, generatedAt: now, model: response.model,
                        inputDigest: digest, inputTokens: response.usage?.input_tokens ?? 0,
                        outputTokens: response.usage?.output_tokens ?? 0)
    }

    private struct Body: Decodable {
        let headline: String
        let points: [Briefing.Point]
    }

    private struct MessageResponse: Decodable {
        struct Block: Decodable {
            let type: String
            let text: String?
        }
        struct Usage: Decodable {
            let input_tokens: Int?
            let output_tokens: Int?
        }
        let model: String
        let content: [Block]
        let stop_reason: String?
        let usage: Usage?
    }

    private struct ErrorEnvelope: Decodable {
        struct Detail: Decodable { let message: String? }
        let error: Detail
    }
}

public enum BriefingError: Error, LocalizedError, Equatable {
    case http(status: Int, message: String?)
    case refused
    case truncated
    case unreadable

    public var errorDescription: String? {
        switch self {
        case .http(401, _): "Your Claude API key was rejected. Check it in Settings."
        case .http(403, _): "This API key isn't allowed to use that model."
        case .http(429, _): "Claude is rate-limiting this key. The briefing will retry later."
        case .http(529, _), .http(503, _): "Claude is busy right now. The briefing will retry later."
        case .http(400, let message?) where message.localizedCaseInsensitiveContains("credit"):
            "Your Anthropic account has no API credits left. Add credits in the Claude Console."
        case .http(let status, let message): message ?? "The briefing request failed (HTTP \(status))."
        case .refused: "Claude declined to write today's briefing."
        case .truncated: "The briefing was cut off. Try again."
        case .unreadable: "The briefing came back in an unexpected format."
        }
    }

    /// Worth retrying automatically on the next refresh.
    public var isTransient: Bool {
        switch self {
        case .http(429, _), .http(500..., _), .truncated: true
        default: false
        }
    }
}
