# Unit Tests — Design Spec

**Date:** 2026-03-30

## Goal

Add a unit test suite covering the core business logic of Evening Watch: streak management, phase state transitions, SOS score tracking, and puzzle data integrity.

## Approach

**UserDefaults injection in StreakStore.** This is a minimal, targeted refactor: change the hardcoded `UserDefaults.standard` reference to an injected dependency with a default value. The singleton `StreakStore.shared` is unchanged in production. Tests create isolated `StreakStore` instances with ephemeral, named UserDefaults suites.

**Do not** inject StreakStore into ViewModels for this scope — that would be a larger refactor not warranted by the current test needs.

## Changes to Production Code

### StreakStore.swift

Two changes only:

1. Change `private let defaults = UserDefaults.standard` → `let defaults: UserDefaults`
2. Change `private init()` → `init(defaults: UserDefaults = .standard)`

`static let shared = StreakStore()` continues to work — calls `init(defaults: .standard)`.

The `init` becomes `internal` (not `public`, not `private`). Tests use `@testable import EveningWatch` to access it.

## Test Target

Add an `EveningWatchTests` test target to `project.yml`:

```yaml
targets:
  EveningWatchTests:
    type: bundle.unit-test
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - EveningWatchTests
    dependencies:
      - target: EveningWatch
    settings:
      base:
        SWIFT_VERSION: "5.9"
```

Test files live in `EveningWatchTests/`.

## Test Framework

**Swift Testing** (`import Testing`). Async-native, clean syntax, compatible with `@MainActor`. All test functions that touch `@MainActor`-isolated types are annotated `@MainActor` or called with `await MainActor.run { }`.

## Test Files and Coverage

### EveningWatchTests/StreakStoreTests.swift

Tests all core streak and phase state logic.

**Helper:** each test creates its own isolated store:
```swift
func makeStore() -> StreakStore {
    StreakStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
}
```

**Cases:**

| Test | Precondition | Action | Expected |
|------|-------------|--------|----------|
| `markSlipResetsStreak` | streak = 3 | markSlip() | streak == 0, slipLogged == true |
| `closeOutNightIncrementsStreak` | inBed = true, slipLogged = false | closeOutNight() | streak == 1, phaseFlags == default |
| `closeOutNightNoOpWhenSlipped` | inBed = true, slipLogged = true | closeOutNight() | streak unchanged |
| `closeOutNightNoOpWhenNotInBed` | inBed = false | closeOutNight() | streak unchanged |
| `markAndUnmarkPhase` | fresh store | markPhaseComplete(.kitchenClosed); unmarkPhaseComplete(.kitchenClosed) | kitchenClosed == false |
| `markAllPhases` | fresh store | mark all 5 phases | all flags true |
| `resetPhasesIfNewDay_sameDay` | phaseDate = today | resetPhasesIfNewDay() | flags preserved |
| `resetPhasesIfNewDay_newDay` | phaseDate = yesterday | resetPhasesIfNewDay() | flags reset |

**Note on `resetPhasesIfNewDay` date injection:** The method reads the stored `phaseDate` key from UserDefaults. To simulate a prior day, write a past date directly to the store's `defaults` under key `"phaseDate"` before calling the method.

### EveningWatchTests/SOSViewModelTests.swift

Tests score accumulation and puzzle navigation. No StreakStore dependency needed (ViewModel reads `store.streak` but score logic is independent).

All tests are `@MainActor` since `SOSViewModel` is `@MainActor`.

**Cases:**

| Test | Action | Expected |
|------|--------|----------|
| `selectCorrectAnswer` | selectAnswer(correctIndex) | totalAnswered == 1, correctAnswers == 1 |
| `selectWrongAnswer` | selectAnswer(wrongIndex) | totalAnswered == 1, correctAnswers == 0 |
| `selectAnswerIsIdempotent` | selectAnswer(x) twice | totalAnswered == 1 |
| `scorePercent_allCorrect` | 3/3 correct | scorePercent == 100 |
| `scorePercent_halfCorrect` | 1/2 correct | scorePercent == 50 |
| `scorePercent_roundsCorrectly` | 1/3 correct | scorePercent == 33 |
| `scorePercent_noAnswers` | no answers | scorePercent == 0 |
| `nextPuzzleAdvances` | nextPuzzle() | puzzleIndex == 1 |
| `nextPuzzleWraps` | puzzleIndex = last, nextPuzzle() | puzzleIndex == 0 |

### EveningWatchTests/PuzzleTests.swift

Validates PuzzleBank data integrity. No `@MainActor` needed.

| Test | Expected |
|------|----------|
| `puzzleBankIsNonEmpty` | PuzzleBank.all.count > 0 |
| `allPuzzlesHaveOptions` | every puzzle: options.count >= 2 |
| `allCorrectIndicesInBounds` | every puzzle: correctIndex < options.count |
| `allPuzzlesHaveExplanations` | every puzzle: !explanation.isEmpty |

## What Is Not Tested

- `HomeViewModel` — tightly coupled to `StreakStore.shared`; business logic covered by StreakStore tests
- `ClaudeService` — network layer; no mock needed for this scope
- `NotificationManager` — requires `UNUserNotificationCenter` mock; out of scope
- Views and navigation

## File Summary

| File | Status |
|------|--------|
| `StreakStore.swift` | Modify (2-line change) |
| `project.yml` | Modify (add test target) |
| `EveningWatchTests/StreakStoreTests.swift` | Create |
| `EveningWatchTests/SOSViewModelTests.swift` | Create |
| `EveningWatchTests/PuzzleTests.swift` | Create |
