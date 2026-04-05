# Hunger Check Flow — Design Spec

**Date:** 2026-04-04

## Goal

Before the SOS intervention, ask the user if they're actually hungry. If not hungry, continue the existing trigger-picker + Claude message + puzzle flow. If hungry, collect what they're about to eat, get Claude's gentle guidance, then let them decide: "I changed my mind" (→ puzzle + timer distraction) or "It's ok" (→ home screen).

Track all food entries for the day in UserDefaults as context for Claude.

## New Flow

```
SOS tapped
  → .hungerCheck  "Are you hungry right now?"
       ↓ No               ↓ Yes
  .trigger            .foodEntry  (free-text input)
  (existing)               ↓
  .intervention       .foodGuidance  (Claude response)
  (existing)           "I changed my mind" → .intervention (puzzle + timer, unchanged)
                        "It's ok"          → home screen
```

The existing `.trigger`, `.intervention`, `.timedOut`, and `.won` steps are completely unchanged.

## Data Model

### `FoodEntry` (new top-level struct in its own file)

```swift
struct FoodEntry: Codable, Equatable {
    let food: String
    let time: Date
}
```

Kept at top level (not nested) so it's accessible to both `StreakStore` and `ClaudeService`. The `time` field is included now for richer Claude context and forward compatibility with photo input.

### `StreakStore` additions

- New key: `Keys.foodLog = "foodLog"`
- New property: `@Published private(set) var foodLog: [FoodEntry]` — loaded from UserDefaults on init, persisted as JSON on change via `didSet`
- New method: `func appendFoodLog(_ food: String)` — creates a `FoodEntry(food: food, time: Date())` and appends to `foodLog`
- `resetPhasesIfNewDay()` also clears `foodLog` (same 6am trigger as phase flags)

## SOSStep enum

Add three cases (in `SOSViewModel.swift`):

```swift
case hungerCheck   // first screen — "Are you hungry?"
case foodEntry     // text field — "What are you going to eat?"
case foodGuidance  // Claude response + two buttons
```

Initial step changes from `.trigger` to `.hungerCheck`.

## SOSViewModel additions

New published properties:
- `@Published var foodInput: String = ""` — bound to the food text field
- `@Published var foodGuidanceMessage: String = ""` — Claude's response
- `@Published var isLoadingFoodGuidance: Bool = false`

New methods:
- `func answerHungry(_ hungry: Bool)` — if `false`, set `step = .trigger`; if `true`, set `step = .foodEntry`
- `func submitFood()` — appends `foodInput` to `store.foodLog`, sets `isLoadingFoodGuidance = true`, fetches `ClaudeService.shared.fetchFoodGuidance(food:log:)`, sets `foodGuidanceMessage`, sets `isLoadingFoodGuidance = false`, sets `step = .foodGuidance`
- `func acceptFood()` — food was ok, dismiss SOS (reset step to `.hungerCheck`, clear `foodInput`)
- `func changedMind()` — calls `startIntervention()` (existing method, unchanged)

`submitFood()` fallback: if `fetchFoodGuidance` throws, `foodGuidanceMessage = "Take a breath before you reach for that. Will you feel good about this in the morning?"` (no error shown to user).

## ClaudeService addition

```swift
func fetchFoodGuidance(food: String, log: [FoodEntry]) async throws -> String
```

- Model: `claude-haiku-4-5-20251001`
- Max tokens: 300
- Delegates to existing `perform(_:)` helper

**Prompt:**

```
The user of Evening Watch, a late-night accountability app, has just told you they're about to eat: [food].

Today's food log:
[none — or list of prior entries, e.g. "- 9:14 PM: chips"]

Write 2-4 sentences. Help them stop and think about whether they'll be happy with this choice in the morning. No shame, no lectures. Be direct and specific to what they said they're about to eat. Mention the prior food log if it adds useful context — otherwise ignore it. Second person, present tense. No em-dashes. No bullet points.
```

Food log formatting: each entry as `"- HH:MM: \(entry.food)"` using `DateFormatter` with format `"h:mm a"`. When log is empty: `"none"`.

## SOSView additions

Three new computed properties (one per new step), wired into the existing `switch vm.step` block:

### `hungerCheckStep`
- Headline: "Are you hungry right now?"
- Two buttons: "Yes, I'm hungry" → `vm.answerHungry(true)`, "No, not really" → `vm.answerHungry(false)`

### `foodEntryStep`
- Headline: "What are you going to eat?"
- `TextField` bound to `vm.foodInput`
- "Get guidance" button (disabled when `foodInput.trimmingCharacters(in: .whitespaces).isEmpty`) → `vm.submitFood()`
- Loading indicator when `vm.isLoadingFoodGuidance`

### `foodGuidanceStep`
- Displays `vm.foodGuidanceMessage` in a card (same style as `messageCard`)
- Two buttons:
  - "I changed my mind." → `vm.changedMind()`
  - "It's ok." → `vm.acceptFood()`

## Testing

### New StreakStore tests (in `StreakStoreTests.swift`)
- `appendFoodLogAddsEntry` — call `appendFoodLog("chips")`, expect `foodLog.count == 1`, `foodLog[0].food == "chips"`
- `appendFoodLogAccumulatesEntries` — call twice, expect `foodLog.count == 2`
- `resetPhasesIfNewDayClearsFoodLog` — append entry, write yesterday's date to `phaseDate`, call `resetPhasesIfNewDay()`, expect `foodLog.isEmpty`
- `resetPhasesIfNewDay_preservesFoodLogSameDay` — append entry, write today's date to `phaseDate`, call `resetPhasesIfNewDay()`, expect `foodLog.count == 1`

### No automated tests for:
- `ClaudeService.fetchFoodGuidance` — network layer
- SOSViewModel step routing — UI behavior
- SOSView — UI testing out of scope

## File Summary

| File | Change |
|------|--------|
| `FoodEntry.swift` | Create — `FoodEntry: Codable, Equatable` |
| `StreakStore.swift` | Add `foodLog` property, `appendFoodLog`, reset logic, `Keys.foodLog` |
| `SOSViewModel.swift` | Add 3 new step cases, new properties, new methods, change initial step |
| `ClaudeService.swift` | Add `fetchFoodGuidance(food:log:)` |
| `SOSView.swift` | Add 3 new step views, wire into switch |
| `EveningWatchTests/StreakStoreTests.swift` | Add 4 new food log tests |

`PuzzleBank.swift`, `HomeView.swift`, `HomeViewModel.swift`, `NotificationManager.swift` — unchanged.
