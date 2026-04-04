import Foundation

enum ClaudeServiceError: LocalizedError {
    case httpError(Int)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .httpError(let code): return "API returned HTTP \(code)"
        case .emptyResponse:       return "API returned no content"
        }
    }
}

// MARK: - Private Codable types

private struct ClaudeRequest: Encodable {
    let model: String
    let max_tokens: Int
    let messages: [Message]

    struct Message: Encodable {
        let role: String
        let content: String
    }
}

private struct ClaudeResponse: Decodable {
    let content: [ContentBlock]

    struct ContentBlock: Decodable {
        let type: String
        let text: String?
    }
}

// MARK: - ClaudeService

actor ClaudeService {
    static let shared = ClaudeService()
    private init() {}

    func fetchSOSMessage(streak: Int, trigger: String, phase: String) async throws -> String {
        let prompt = buildPrompt(streak: streak, trigger: trigger, phase: phase)

        var urlRequest = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json",   forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(Secrets.apiKey,        forHTTPHeaderField: "x-api-key")
        urlRequest.setValue("2023-06-01",          forHTTPHeaderField: "anthropic-version")

        let body = ClaudeRequest(
            model: "claude-haiku-4-5-20251001",
            max_tokens: 300,
            messages: [.init(role: "user", content: prompt)]
        )
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw ClaudeServiceError.httpError(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        guard let text = decoded.content.first(where: { $0.type == "text" })?.text else {
            throw ClaudeServiceError.emptyResponse
        }
        return text
    }

    func fetchPuzzles(count: Int = 10) async throws -> [Puzzle] {
        let prompt = """
        Generate \(count) multiple-choice quiz puzzles for a late-night distraction game.
        Mix these categories: vocabulary, analogies, trivia (history or geography), \
        lateral thinking, odd-one-out.

        Rules:
        - Exactly 4 options per puzzle
        - One correct answer (correctIndex is 0-based)
        - A 1-2 sentence explanation
        - Vary difficulty — some easy, some challenging
        - No food, eating, or snacking references

        Return ONLY a JSON array, no other text:
        [
          {
            "question": "...",
            "options": ["...", "...", "...", "..."],
            "correctIndex": 0,
            "explanation": "..."
          }
        ]
        """

        var urlRequest = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(Secrets.apiKey,     forHTTPHeaderField: "x-api-key")
        urlRequest.setValue("2023-06-01",       forHTTPHeaderField: "anthropic-version")

        let body = ClaudeRequest(
            model: "claude-haiku-4-5-20251001",
            max_tokens: 1500,
            messages: [.init(role: "user", content: prompt)]
        )
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw ClaudeServiceError.httpError(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        guard let text = decoded.content.first(where: { $0.type == "text" })?.text else {
            throw ClaudeServiceError.emptyResponse
        }

        let puzzles = PuzzleParser.parse(text)
        if puzzles.isEmpty { throw ClaudeServiceError.emptyResponse }
        return puzzles
    }

    // MARK: - Private helpers

    private func buildPrompt(streak: Int, trigger: String, phase: String) -> String {
        let timeString: String = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f.string(from: Date())
        }()

        return """
        You are the Evening Watch app's accountability coach. The user is about to snack late at night.

        Context:
        - Current time: \(timeString)
        - Phase: \(phase)
        - Clean streak: \(streak) nights
        - Trigger: \(trigger)

        Write 3-4 sentences that:
        1. Acknowledge their streak and affirm they are strong enough to get through this
        2. Name the real cost of eating: a few minutes of relief, then feeling physically and emotionally worse
        3. Name the real reward of not eating: genuine pride and getting healthier over time
        4. Feel personal and direct — not like a generic app notification

        Tone: warm but firm. No bullet points. No lists. Speak directly to them in second person.
        """
    }
}
