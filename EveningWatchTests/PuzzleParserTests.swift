import Testing
@testable import EveningWatch

struct PuzzleParserTests {

    // Sample valid JSON for reuse across tests
    private let validJSON = """
    [
      {
        "question": "What does ephemeral mean?",
        "options": ["Lasting forever", "Short-lived", "Very heavy", "Deeply sad"],
        "correctIndex": 1,
        "explanation": "Ephemeral means lasting a very short time."
      },
      {
        "question": "Composer is to symphony as architect is to ___",
        "options": ["Brick", "Blueprint", "Building", "Hammer"],
        "correctIndex": 2,
        "explanation": "A composer creates a symphony; an architect creates a building."
      }
    ]
    """

    @Test func parsesValidJSON() {
        let puzzles = PuzzleParser.parse(validJSON)
        #expect(puzzles.count == 2)
        #expect(puzzles[0].question == "What does ephemeral mean?")
        #expect(puzzles[0].correctIndex == 1)
        #expect(puzzles[1].correctIndex == 2)
    }

    @Test func parsesJSONWithSurroundingText() {
        let wrapped = "Here are your puzzles:\n\n" + validJSON + "\n\nEnjoy!"
        let puzzles = PuzzleParser.parse(wrapped)
        #expect(puzzles.count == 2)
    }

    @Test func returnsEmptyOnMalformedJSON() {
        let puzzles = PuzzleParser.parse("not json at all")
        #expect(puzzles.isEmpty)
    }

    @Test func returnsEmptyOnEmptyArray() {
        let puzzles = PuzzleParser.parse("[]")
        #expect(puzzles.isEmpty)
    }

    @Test func filtersOutOfBoundsCorrectIndex() {
        let json = """
        [
          {
            "question": "Valid puzzle",
            "options": ["A", "B", "C", "D"],
            "correctIndex": 99,
            "explanation": "Index 99 is out of bounds."
          },
          {
            "question": "What does ephemeral mean?",
            "options": ["Lasting forever", "Short-lived", "Very heavy", "Deeply sad"],
            "correctIndex": 1,
            "explanation": "Ephemeral means lasting a very short time."
          }
        ]
        """
        let puzzles = PuzzleParser.parse(json)
        #expect(puzzles.count == 1)
        #expect(puzzles[0].question == "What does ephemeral mean?")
    }

    @Test func handlesMinimalValidPuzzle() {
        let json = """
        [
          {
            "question": "Pick one",
            "options": ["Yes", "No"],
            "correctIndex": 0,
            "explanation": "Yes is correct."
          }
        ]
        """
        let puzzles = PuzzleParser.parse(json)
        #expect(puzzles.count == 1)
        #expect(puzzles[0].options.count == 2)
        #expect(puzzles[0].correctIndex == 0)
    }

    @Test func filtersNegativeCorrectIndex() {
        let json = """
        [
          {
            "question": "Bad puzzle",
            "options": ["A", "B", "C", "D"],
            "correctIndex": -1,
            "explanation": "Negative index should be filtered."
          }
        ]
        """
        let puzzles = PuzzleParser.parse(json)
        #expect(puzzles.isEmpty)
    }

    @Test func filtersEmptyOptions() {
        let json = """
        [
          {
            "question": "Empty options puzzle",
            "options": [],
            "correctIndex": 0,
            "explanation": "Empty options should be filtered."
          }
        ]
        """
        let puzzles = PuzzleParser.parse(json)
        #expect(puzzles.isEmpty)
    }
}
