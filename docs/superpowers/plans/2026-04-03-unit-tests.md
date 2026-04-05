# Unit Tests Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a unit test suite covering streak management, phase state, SOS score logic, and puzzle data integrity.

**Architecture:** Inject `UserDefaults` into `StreakStore` via a default-parameter `init` so tests can pass an ephemeral named suite; keep `StreakStore.shared` unchanged. Tests use Swift Testing (`import Testing`) with `@MainActor` on structs that touch `@MainActor`-isolated types.

**Tech Stack:** Swift Testing (Xcode 16 / iOS 17+), `@testable import EveningWatch`, xcodegen

---

## File Map

| File | Change |
|------|--------|
| `StreakStore.swift` | Modify: 2 lines — expose `defaults` and make `init` injectable |
| `project.yml` | Modify: add `EveningWatchTests` unit-test target |
| `EveningWatchTests/StreakStoreTests.swift` | Create |
| `EveningWatchTests/SOSViewModelTests.swift` | Create |
| `EveningWatchTests/PuzzleTests.swift` | Create |

---

### Task 1: Inject UserDefaults into StreakStore and add test target

**Files:**
- Modify: `StreakStore.swift:31` (change `private let defaults`)
- Modify: `StreakStore.swift:62` (change `private init()`)
- Modify: `project.yml`

- [ ] **Step 1: Change `private let defaults` to an injectable property**

In `StreakStore.swift`, replace line 31:

```swift
// Before
private let defaults = UserDefaults.standard
```

```swift
// After
let defaults: UserDefaults
```

- [ ] **Step 2: Change `private init()` to accept a defaults parameter**

In `StreakStore.swift`, replace line 62:

```swift
// Before
private init() {
    streak = defaults.integer(forKey: Keys.streak)
```

```swift
// After
init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    streak = defaults.integer(forKey: Keys.streak)
```

After this change the full `init` block looks like:

```swift
init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    streak = defaults.integer(forKey: Keys.streak)
    if let data = defaults.data(forKey: Keys.phaseFlags),
       let flags = try? JSONDecoder().decode(PhaseFlags.self, from: data) {
        phaseFlags = flags
    } else {
        phaseFlags = PhaseFlags()
    }
}
```

The `static let shared = StreakStore()` line is unchanged — it calls `init(defaults: .standard)` via the default parameter.

- [ ] **Step 3: Add the test target to `project.yml`**

Append this target inside the `targets:` block, after the `EveningWatch` target entry:

```yaml
  EveningWatchTests:
    type: bundle.unit-test
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - path: EveningWatchTests
    dependencies:
      - target: EveningWatch
    settings:
      base:
        SWIFT_VERSION: "5.9"
```

- [ ] **Step 4: Regenerate the Xcode project**

```bash
cd /Users/jgoleary/evening-watch && xcodegen generate
```

Expected: `✔ Generated: EveningWatch.xcodeproj`

- [ ] **Step 5: Create the test directory**

```bash
mkdir -p /Users/jgoleary/evening-watch/EveningWatchTests
```

- [ ] **Step 6: Build to verify no regressions**

Open `EveningWatch.xcodeproj` in Xcode, select the `EveningWatch` scheme, and press ⌘B.

Expected: Build Succeeded with 0 errors.

- [ ] **Step 7: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add StreakStore.swift project.yml EveningWatch.xcodeproj
git commit -m "refactor: inject UserDefaults into StreakStore, add test target"
```

---

### Task 2: StreakStore unit tests

**Files:**
- Create: `EveningWatchTests/StreakStoreTests.swift`

- [ ] **Step 1: Create `StreakStoreTests.swift`**

```swift
import Testing
import Foundation
@testable import EveningWatch

@MainActor
struct StreakStoreTests {

    // Each test gets its own isolated UserDefaults suite — no shared state.
    private func makeStore() -> StreakStore {
        StreakStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    }

    // MARK: - markSlip

    @Test func markSlipResetsStreak() {
        let store = makeStore()
        store.markPhaseComplete(.inBed)
        store.closeOutNight()          // streak becomes 1
        store.markSlip()
        #expect(store.streak == 0)
        #expect(store.phaseFlags.slipLogged == true)
    }

    // MARK: - closeOutNight

    @Test func closeOutNightIncrementsStreak() {
        let store = makeStore()
        store.markPhaseComplete(.inBed)
        store.closeOutNight()
        #expect(store.streak == 1)
        #expect(store.phaseFlags == PhaseFlags())   // all flags reset
    }

    @Test func closeOutNightNoOpWhenSlipped() {
        let store = makeStore()
        store.markPhaseComplete(.inBed)
        store.markSlip()               // slipLogged = true, streak = 0
        store.closeOutNight()          // guard fails: slipLogged is true
        #expect(store.streak == 0)
    }

    @Test func closeOutNightNoOpWhenNotInBed() {
        let store = makeStore()
        let before = store.streak
        store.closeOutNight()          // guard fails: inBed is false
        #expect(store.streak == before)
    }

    @Test func closeOutNightAccumulatesStreak() {
        let store = makeStore()
        for _ in 1...3 {
            store.markPhaseComplete(.inBed)
            store.closeOutNight()
        }
        #expect(store.streak == 3)
    }

    // MARK: - markPhaseComplete / unmarkPhaseComplete

    @Test func markAndUnmarkPhase() {
        let store = makeStore()
        store.markPhaseComplete(.kitchenClosed)
        #expect(store.phaseFlags.kitchenClosed == true)
        store.unmarkPhaseComplete(.kitchenClosed)
        #expect(store.phaseFlags.kitchenClosed == false)
    }

    @Test func markAllPhases() {
        let store = makeStore()
        for phase in Phase.allCases {
            store.markPhaseComplete(phase)
        }
        #expect(store.phaseFlags.kitchenClosed == true)
        #expect(store.phaseFlags.teethBrushed  == true)
        #expect(store.phaseFlags.laptopLocked  == true)
        #expect(store.phaseFlags.atPiano       == true)
        #expect(store.phaseFlags.inBed         == true)
    }

    // MARK: - resetPhasesIfNewDay

    @Test func resetPhasesIfNewDay_preservesFlagsOnSameDay() {
        let store = makeStore()
        // Simulate that phases were set today by writing today's date to the
        // same defaults suite under the key the method reads.
        store.defaults.set(Date(), forKey: "phaseDate")
        store.markPhaseComplete(.kitchenClosed)
        store.resetPhasesIfNewDay()
        #expect(store.phaseFlags.kitchenClosed == true)  // unchanged
    }

    @Test func resetPhasesIfNewDay_resetsFlagsOnNewDay() {
        let store = makeStore()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        store.defaults.set(yesterday, forKey: "phaseDate")
        store.markPhaseComplete(.kitchenClosed)
        store.resetPhasesIfNewDay()
        #expect(store.phaseFlags.kitchenClosed == false)  // reset
    }
}
```

- [ ] **Step 2: Run the tests**

In Xcode select the `EveningWatchTests` scheme (or ⌘U from the test file). All 10 tests should pass.

Alternatively from the command line (replace simulator name if needed):

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: `Test Suite 'StreakStoreTests' passed`

- [ ] **Step 3: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add EveningWatchTests/StreakStoreTests.swift
git commit -m "test: add StreakStore unit tests"
```

---

### Task 3: SOSViewModel score logic tests

**Files:**
- Create: `EveningWatchTests/SOSViewModelTests.swift`

These tests cover `selectAnswer`, `scorePercent`, and `nextPuzzle`. They don't need an isolated `StreakStore` because none of this logic reads from UserDefaults.

- [ ] **Step 1: Create `SOSViewModelTests.swift`**

```swift
import Testing
@testable import EveningWatch

@MainActor
struct SOSViewModelTests {

    // MARK: - selectAnswer

    @Test func selectCorrectAnswerIncrementsCorrectAnswers() {
        let vm = SOSViewModel()
        let correct = vm.currentPuzzle.correctIndex
        vm.selectAnswer(correct)
        #expect(vm.totalAnswered == 1)
        #expect(vm.correctAnswers == 1)
    }

    @Test func selectWrongAnswerDoesNotIncrementCorrectAnswers() {
        let vm = SOSViewModel()
        let wrong = (vm.currentPuzzle.correctIndex + 1) % vm.currentPuzzle.options.count
        vm.selectAnswer(wrong)
        #expect(vm.totalAnswered == 1)
        #expect(vm.correctAnswers == 0)
    }

    @Test func selectAnswerIsIdempotentAfterFirstTap() {
        let vm = SOSViewModel()
        vm.selectAnswer(0)
        vm.selectAnswer(0)
        #expect(vm.totalAnswered == 1)
    }

    // MARK: - scorePercent

    @Test func scorePercent_zeroWhenNoAnswers() {
        let vm = SOSViewModel()
        #expect(vm.scorePercent == 0)
    }

    @Test func scorePercent_100WhenAllCorrect() {
        let vm = SOSViewModel()
        // Answer 3 puzzles correctly in a row
        for _ in 0..<3 {
            vm.selectAnswer(vm.currentPuzzle.correctIndex)
            vm.nextPuzzle()
        }
        #expect(vm.scorePercent == 100)
    }

    @Test func scorePercent_50WhenHalfCorrect() {
        let vm = SOSViewModel()
        // Directly set counters — scorePercent is a pure computed property
        vm.correctAnswers = 1
        vm.totalAnswered  = 2
        #expect(vm.scorePercent == 50)
    }

    @Test func scorePercent_roundsDown() {
        let vm = SOSViewModel()
        // 1/3 = 33.33... → rounds to 33
        vm.correctAnswers = 1
        vm.totalAnswered  = 3
        #expect(vm.scorePercent == 33)
    }

    @Test func scorePercent_roundsUp() {
        let vm = SOSViewModel()
        // 2/3 = 66.67... → rounds to 67
        vm.correctAnswers = 2
        vm.totalAnswered  = 3
        #expect(vm.scorePercent == 67)
    }

    // MARK: - nextPuzzle

    @Test func nextPuzzleAdvancesIndex() {
        let vm = SOSViewModel()
        let before = vm.puzzleIndex
        vm.nextPuzzle()
        #expect(vm.puzzleIndex == before + 1)
    }

    @Test func nextPuzzleWrapsAtEnd() {
        let vm = SOSViewModel()
        vm.puzzleIndex = vm.puzzles.count - 1
        vm.nextPuzzle()
        #expect(vm.puzzleIndex == 0)
    }

    @Test func nextPuzzleResetsAnsweredState() {
        let vm = SOSViewModel()
        vm.selectAnswer(0)
        #expect(vm.puzzleAnswered == true)
        vm.nextPuzzle()
        #expect(vm.puzzleAnswered == false)
        #expect(vm.selectedAnswer == nil)
    }
}
```

- [ ] **Step 2: Run the tests**

In Xcode press ⌘U from the test file, or:

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: `Test Suite 'SOSViewModelTests' passed`

- [ ] **Step 3: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add EveningWatchTests/SOSViewModelTests.swift
git commit -m "test: add SOSViewModel score logic tests"
```

---

### Task 4: PuzzleBank data integrity tests

**Files:**
- Create: `EveningWatchTests/PuzzleTests.swift`

These are not `@MainActor` — `PuzzleBank` is a pure value-type struct with no async or actor isolation.

- [ ] **Step 1: Create `PuzzleTests.swift`**

```swift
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
```

- [ ] **Step 2: Run the tests**

Press ⌘U in Xcode, or:

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: `Test Suite 'PuzzleTests' passed`

- [ ] **Step 3: Run the full suite one final time**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite 'All tests'|passed|failed)"
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 4: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add EveningWatchTests/PuzzleTests.swift
git commit -m "test: add PuzzleBank data integrity tests"
```
