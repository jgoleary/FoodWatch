import Testing
@testable import EveningWatch

struct PuzzleTests {

    @Test func puzzleBankIsNonEmpty() {
        #expect(PuzzleBank.all.count > 0)
    }

    @Test func allPuzzlesHaveAtLeastTwoOptions() {
        for puzzle in PuzzleBank.all {
            #expect(puzzle.options.count >= 2,
                    "Puzzle '\(puzzle.question)' has fewer than 2 options")
        }
    }

    @Test func allCorrectIndicesAreInBounds() {
        for puzzle in PuzzleBank.all {
            #expect(puzzle.correctIndex >= 0,
                    "Puzzle '\(puzzle.question)' has negative correctIndex")
            #expect(puzzle.correctIndex < puzzle.options.count,
                    "Puzzle '\(puzzle.question)' correctIndex out of bounds")
        }
    }

    @Test func allPuzzlesHaveNonEmptyExplanations() {
        for puzzle in PuzzleBank.all {
            #expect(!puzzle.explanation.isEmpty,
                    "Puzzle '\(puzzle.question)' has an empty explanation")
        }
    }

    @Test func allPuzzlesHaveNonEmptyQuestions() {
        for puzzle in PuzzleBank.all {
            #expect(!puzzle.question.isEmpty)
        }
    }
}
