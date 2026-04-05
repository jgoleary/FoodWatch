# AI Puzzle Generation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the static puzzle bank with 10 Claude-generated puzzles fetched in parallel with the SOS motivational message each session.

**Architecture:** A new `PuzzleParser` utility decodes Claude's JSON response into `[Puzzle]`. `ClaudeService` gains a `fetchPuzzles()` method that calls the API and delegates parsing to `PuzzleParser`. `SOSViewModel.startIntervention()` fires both API calls in parallel via `async let` and falls back to the static bank on failure.

**Tech Stack:** Swift async/await, Claude Haiku API (`claude-haiku-4-5-20251001`), Swift Testing

---

## File Map

| File | Change |
|------|--------|
| `PuzzleParser.swift` | Create — pure JSON parsing utility |
| `EveningWatchTests/PuzzleParserTests.swift` | Create — 6 unit tests |
| `ClaudeService.swift` | Add `fetchPuzzles(count:)` method |
| `SOSViewModel.swift` | Update `startIntervention()` — parallel fetch + fallback |
| `SOSView.swift` | Hide puzzle card and survived button while loading |

---

### Task 1: PuzzleParser — TDD

**Files:**
- Create: `PuzzleParser.swift`
- Create: `EveningWatchTests/PuzzleParserTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `EveningWatchTests/PuzzleParserTests.swift`:

```swift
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
}
```

- [ ] **Step 2: Run tests to verify they fail (PuzzleParser doesn't exist yet)**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(error:|Build FAILED)"
```

Expected: compile error — `PuzzleParser` not found.

- [ ] **Step 3: Create `PuzzleParser.swift`**

```swift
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
        guard let start = json.firstIndex(of: "["),
              let end = json.lastIndex(of: "]") else { return [] }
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
```

- [ ] **Step 4: Run xcodegen to register both new files**

```bash
cd /Users/jgoleary/evening-watch && xcodegen generate
```

Expected: `✔ Generated: EveningWatch.xcodeproj`

- [ ] **Step 5: Run tests — all 6 PuzzleParser tests should pass**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite|passed|failed|error:)"
```

Expected: `Test Suite 'PuzzleParserTests' passed` (6 tests), plus all prior tests still passing (25 total → 31).

- [ ] **Step 6: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add PuzzleParser.swift EveningWatchTests/PuzzleParserTests.swift EveningWatch.xcodeproj
git commit -m "feat: add PuzzleParser with unit tests"
```

---

### Task 2: ClaudeService — add `fetchPuzzles`

**Files:**
- Modify: `ClaudeService.swift`

- [ ] **Step 1: Add `fetchPuzzles` to `ClaudeService`**

In `ClaudeService.swift`, add the following method after `fetchSOSMessage` (after line 70, before the `// MARK: - Private helpers` comment):

```swift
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
```

- [ ] **Step 2: Build to verify it compiles**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add ClaudeService.swift
git commit -m "feat: add ClaudeService.fetchPuzzles"
```

---

### Task 3: SOSViewModel — parallel fetch with fallback

**Files:**
- Modify: `SOSViewModel.swift`

- [ ] **Step 1: Replace `startIntervention()` with the parallel version**

In `SOSViewModel.swift`, replace the entire `startIntervention()` method (lines 65–92) with:

```swift
func startIntervention() {
    guard let trigger = selectedTrigger else { return }
    step = .intervention
    isLoadingMessage = true

    Task {
        async let messageResult = ClaudeService.shared.fetchSOSMessage(
            streak: store.streak,
            trigger: trigger,
            phase: phaseLabel
        )
        async let puzzleResult = ClaudeService.shared.fetchPuzzles()

        let message = try? await messageResult
        let generated = try? await puzzleResult

        claudeMessage = message ?? "You've made it this far — \(store.streak) clean nights. This feeling will pass in minutes. Stay strong."
        puzzles = (generated?.isEmpty == false ? generated! : PuzzleBank.all).shuffled()
        isLoadingMessage = false
    }

    timerTask = Task {
        while secondsRemaining > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if Task.isCancelled { return }
            secondsRemaining -= 1
        }
        step = .timedOut
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add SOSViewModel.swift
git commit -m "feat: fetch puzzles in parallel with SOS message"
```

---

### Task 4: SOSView — hide puzzle card while loading

**Files:**
- Modify: `SOSView.swift`

The puzzle card should not appear while `isLoadingMessage` is true (both fetches are in flight). Currently `interventionStep` always renders `puzzleCard` and the "I didn't snack" button. Wrap them in a condition.

- [ ] **Step 1: Update `interventionStep` in `SOSView.swift`**

Replace lines 83–113 (the `interventionStep` computed property) with:

```swift
private var interventionStep: some View {
    ScrollView {
        VStack(spacing: 20) {
            // Timer bar
            timerBar
                .padding(.top, 16)

            // Claude message card
            messageCard

            // Puzzle card and survived button appear once both fetches complete
            if !vm.isLoadingMessage {
                // Puzzle card
                puzzleCard

                // Survived button
                Button {
                    vm.markSurvived()
                } label: {
                    Text("I didn't snack")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.green.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.bottom, 40)
                .accessibilityLabel("I didn't snack — mark as survived")
            }
        }
        .padding(.horizontal, 20)
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Run the full test suite to confirm nothing is broken**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite 'All tests'|passed|failed)"
```

Expected: `Test Suite 'All tests' passed` — 31 tests.

- [ ] **Step 4: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add SOSView.swift
git commit -m "feat: hide puzzle card while SOS content loads"
```
