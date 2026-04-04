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
        let body = ClaudeRequest(
            model: "claude-haiku-4-5-20251001",
            max_tokens: 300,
            messages: [.init(role: "user", content: prompt)]
        )
        return try await perform(body)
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
        let body = ClaudeRequest(
            model: "claude-haiku-4-5-20251001",
            max_tokens: 1500,
            messages: [.init(role: "user", content: prompt)]
        )
        let text = try await perform(body)
        let puzzles = PuzzleParser.parse(text)
        if puzzles.isEmpty { throw ClaudeServiceError.emptyResponse }
        return puzzles
    }

    func fetchFoodGuidance(food: String, log: [FoodEntry]) async throws -> String {
        let logText = log.isEmpty
            ? "none"
            : log.map { "- \(ClaudeService.foodTimeFormatter.string(from: $0.time)): \($0.food)" }.joined(separator: "\n")

        let prompt = """
        The user of Evening Watch, a late-night accountability app, has just told you they're about to eat: \(food).

        Today's food log:
        \(logText)

        Write 2-4 sentences. Help them stop and think about whether they'll be happy with this choice in the morning. No shame, no lectures. Be direct and specific to what they said they're about to eat. Mention the prior food log if it adds useful context — otherwise ignore it. Second person, present tense. No em-dashes. No bullet points.
        """

        let body = ClaudeRequest(
            model: "claude-haiku-4-5-20251001",
            max_tokens: 300,
            messages: [.init(role: "user", content: prompt)]
        )
        return try await perform(body)
    }

    // MARK: - Private helpers

    private func perform(_ body: ClaudeRequest) async throws -> String {
        var urlRequest = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(Secrets.apiKey,     forHTTPHeaderField: "x-api-key")
        urlRequest.setValue("2023-06-01",       forHTTPHeaderField: "anthropic-version")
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

    private static let foodTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    private static let angles: [String] = [
        "Zoom out. Write about who they're becoming over weeks and months — not about tonight specifically.",
        "Be direct. Name exactly what's happening: the craving, what's driving it, and what giving in actually costs.",
        "Be curious. Invite them to notice what they're really looking for right now — and whether food will actually give it to them.",
        "Make the streak feel real. They're close to something they've earned. Make it feel stupid to lose it over a craving that'll pass in ten minutes.",
        "Acknowledge it's hard. It's late, they're tired, and the fact they opened this app says something. Build on that.",
        "Challenge them. They're more capable than they're giving themselves credit for right now. Say so.",
        "Focus on tomorrow morning. Describe the specific feeling of waking up having held the line — and contrast it with the alternative.",
    ]

    private func buildPrompt(streak: Int, trigger: String, phase: String) -> String {
        let timeString: String = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f.string(from: Date())
        }()

        let angle = ClaudeService.angles.randomElement() ?? ClaudeService.angles[0]

        return """
        You are the voice of Evening Watch, a late-night accountability app. The user is standing in their kitchen at \(timeString), about to eat something they don't want to eat.

        Context:
        - Clean streak: \(streak) nights
        - Trigger: \(trigger)
        - Phase: \(phase)

        Approach: \(angle)

        Write 2-4 sentences. Rules:
        - No opening that leads with the streak count ("You've made it X nights" as an opener is forbidden)
        - No bullet points, no lists, no em-dashes
        - Don't summarize what you're about to say — just say it
        - Don't sound like an app notification or a self-help book
        - Second person, present tense, human voice
        """
    }
}
