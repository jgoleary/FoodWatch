import Foundation

enum PuzzleParser {

    private struct DTO: Codable {
        let question: String
        let options: [String]
        let correctIndex: Int
        let explanation: String
    }

    /// Parses a JSON array of puzzles from a raw string.
    /// Tolerates surrounding text (e.g. Claude preamble before the `[`).
    /// Returns `[]` on any failure — never throws.
    static func parse(_ json: String) -> [Puzzle] {
        guard let startRange = json.range(of: "[{") ?? json.range(of: "[\n  {") ?? json.range(of: "[\n{"),
              let end = json.lastIndex(of: "]") else { return [] }
        let start = startRange.lowerBound
        guard start < end else { return [] }
        let slice = String(json[start...end])
        guard let data = slice.data(using: .utf8),
              let dtos = try? JSONDecoder().decode([DTO].self, from: data),
              !dtos.isEmpty else { return [] }
        return dtos.compactMap { dto in
            guard dto.correctIndex >= 0, dto.correctIndex < dto.options.count else { return nil }
            return Puzzle(
                question: dto.question,
                options: dto.options,
                correctIndex: dto.correctIndex,
                explanation: dto.explanation
            )
        }
    }
}
