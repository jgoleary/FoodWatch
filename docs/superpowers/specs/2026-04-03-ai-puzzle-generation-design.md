# AI Puzzle Generation — Design Spec

**Date:** 2026-04-03

## Goal

Replace the static puzzle bank with Claude-generated puzzles fetched in parallel with the SOS motivational message. Every session gets 10 fresh, varied puzzles. The static bank remains as a silent fallback.

## Approach

Fetch puzzles from the Claude API (Haiku) in parallel with the existing `fetchSOSMessage` call. Both fire as `async let` in `startIntervention()`. The intervention screen appears when both are ready — no extra wait beyond what already exists. On failure, fall back to `PuzzleBank.all.shuffled()` silently.

## Components

### 1. `ClaudeService` — add `fetchPuzzles`

New method on the existing `ClaudeService` singleton:

```swift
func fetchPuzzles(count: Int = 10) async throws -> [Puzzle]
```

- Model: `claude-haiku-4-5-20251001`
- Max tokens: 1500
- Prompt instructs Claude to return **only** a JSON array — no surrounding text

**Prompt:**

```
Generate 10 multiple-choice quiz puzzles for a late-night distraction game.
Mix these categories: vocabulary, analogies, trivia (history or geography),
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
```

The method calls `PuzzleParser.parse(_:)` on the raw response string and returns the result. If parsing yields an empty array, it throws so the caller can fall back.

### 2. `PuzzleParser` — new file

Pure static enum. No dependencies, no actor isolation. Fully unit-testable.

```swift
enum PuzzleParser {
    static func parse(_ json: String) -> [Puzzle]
}
```

**Behavior:**
1. Finds the first `[` and last `]` in the string to extract the JSON array (handles Claude adding text before or after)
2. Decodes the slice with `JSONDecoder` into an internal `Codable` DTO type
3. Filters out any entries where `correctIndex` is out of bounds or `options` is empty
4. Returns `[Puzzle]`; returns `[]` on any failure (no throws — callers treat empty as failure)

**Internal DTO:**
```swift
private struct DTO: Codable {
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}
```

### 3. `SOSViewModel` — update `startIntervention()`

Fire both network calls in parallel:

```swift
func startIntervention() {
    guard let trigger = selectedTrigger else { return }
    step = .intervention
    isLoadingMessage = true

    Task {
        async let messageResult = ClaudeService.shared.fetchSOSMessage(
            streak: store.streak, trigger: trigger, phase: phaseLabel)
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

### 4. `SOSView` — hide puzzle card while loading

Add `isLoadingMessage` guard to `puzzleCard` in `interventionStep`. While both fetches are in flight, only the timer bar and message loading indicator are shown. Once loading completes, the puzzle card appears alongside the message.

In `interventionStep`, wrap `puzzleCard` and the "I didn't snack" button in a condition:

```swift
if !vm.isLoadingMessage {
    puzzleCard
    // survived button
}
```

## Error Handling

| Failure | Result |
|---------|--------|
| Network error on `fetchPuzzles` | `try?` catches → `generated` is nil → static bank used |
| JSON parse failure | `PuzzleParser.parse` returns `[]` → static bank used |
| Partial parse (some invalid) | Valid puzzles kept; if count ≥ 1, used as-is |
| `fetchSOSMessage` failure | Existing fallback string shown (unchanged) |

No error is surfaced to the user in any case.

## Testing

### `PuzzleParserTests.swift` (new)

Unit tests for `PuzzleParser.parse(_:)` — no network, no mocks needed:

| Test | Input | Expected |
|------|-------|----------|
| `parsesValidJSON` | Well-formed JSON array of 10 puzzles | 10 `Puzzle` values |
| `parsesJSONWithSurroundingText` | "Here are your puzzles:\n[...]" | Same puzzles extracted |
| `returnsEmptyOnMalformedJSON` | `"not json"` | `[]` |
| `filtersOutOfBoundsCorrectIndex` | JSON with one entry where `correctIndex == 99` | That entry excluded |
| `returnsEmptyOnEmptyArray` | `"[]"` | `[]` |
| `handlesMinimalValidPuzzle` | Single-entry array, 2 options, index 0 | 1 `Puzzle` |

No changes to `StreakStoreTests`, `SOSViewModelTests`, or `PuzzleTests`.

## File Summary

| File | Change |
|------|--------|
| `ClaudeService.swift` | Add `fetchPuzzles(count:)` method |
| `PuzzleParser.swift` | Create — pure parsing utility |
| `SOSViewModel.swift` | Update `startIntervention()` — parallel fetch, fallback |
| `SOSView.swift` | Hide puzzle card and survived button while `isLoadingMessage` |
| `EveningWatchTests/PuzzleParserTests.swift` | Create — 6 unit tests |

`PuzzleBank.swift` is unchanged — it remains as the fallback source.
