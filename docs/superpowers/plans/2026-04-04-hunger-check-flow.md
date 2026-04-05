# Hunger Check Flow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a hunger check as the first SOS screen, branching into a food-entry + Claude guidance path (hungry) or the existing trigger-picker flow (not hungry), with daily food log tracking in UserDefaults.

**Architecture:** New `FoodEntry` struct persisted in `StreakStore`. Three new `SOSStep` cases route through `SOSViewModel` which gains `submitFood`, `answerHungry`, `changedMind`, and `acceptFood` methods. `ClaudeService` gains `fetchFoodGuidance`. `SOSView` adds three new step views.

**Tech Stack:** SwiftUI, Swift async/await, `UserDefaults`, Claude Haiku API, Swift Testing

---

## File Map

| File | Change |
|------|--------|
| `FoodEntry.swift` | Create — `FoodEntry: Codable, Equatable` |
| `StreakStore.swift` | Add `foodLog`, `appendFoodLog(_:)`, reset logic, `Keys.foodLog` |
| `EveningWatchTests/StreakStoreTests.swift` | Add 4 food log tests |
| `ClaudeService.swift` | Add `fetchFoodGuidance(food:log:)` |
| `SOSViewModel.swift` | New step cases, new properties, new methods, change initial step |
| `SOSView.swift` | Three new step views, wire into `switch vm.step` |

---

### Task 1: FoodEntry + StreakStore food log (TDD)

**Files:**
- Create: `FoodEntry.swift`
- Modify: `StreakStore.swift`
- Modify: `EveningWatchTests/StreakStoreTests.swift`

- [ ] **Step 1: Add 4 failing tests to `StreakStoreTests.swift`**

Append these tests inside the `StreakStoreTests` struct (before the closing `}`):

```swift
// MARK: - foodLog

@Test func appendFoodLogAddsEntry() {
    let store = makeStore()
    store.appendFoodLog("chips")
    #expect(store.foodLog.count == 1)
    #expect(store.foodLog[0].food == "chips")
}

@Test func appendFoodLogAccumulatesEntries() {
    let store = makeStore()
    store.appendFoodLog("chips")
    store.appendFoodLog("ice cream")
    #expect(store.foodLog.count == 2)
    #expect(store.foodLog[1].food == "ice cream")
}

@Test func resetPhasesIfNewDayClearsFoodLog() {
    let store = makeStore()
    store.appendFoodLog("chips")
    let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
    store.defaults.set(yesterday, forKey: StreakStore.Keys.phaseDate)
    store.resetPhasesIfNewDay()
    #expect(store.foodLog.isEmpty)
}

@Test func resetPhasesIfNewDay_preservesFoodLogSameDay() {
    let store = makeStore()
    store.appendFoodLog("chips")
    store.defaults.set(Date(), forKey: StreakStore.Keys.phaseDate)
    store.resetPhasesIfNewDay()
    #expect(store.foodLog.count == 1)
}
```

- [ ] **Step 2: Run tests to confirm they fail (FoodEntry and appendFoodLog don't exist yet)**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  2>&1 | grep -E "(error:|Build FAILED)" | head -5
```

Expected: compile error — `appendFoodLog` / `FoodEntry` not found.

- [ ] **Step 3: Create `FoodEntry.swift`**

```swift
import Foundation

struct FoodEntry: Codable, Equatable {
    let food: String
    let time: Date
}
```

- [ ] **Step 4: Run xcodegen to register `FoodEntry.swift`**

```bash
cd /Users/jgoleary/evening-watch && xcodegen generate
```

Expected: `✔ Generated: EveningWatch.xcodeproj`

- [ ] **Step 5: Modify `StreakStore.swift` to add food log support**

**5a.** Add `foodLog` to the `Keys` enum (after `phaseDate`):

```swift
enum Keys {
    static let streak        = "streak"
    static let lastCleanDate = "lastCleanDate"
    static let phaseFlags    = "phaseFlags"
    static let phaseDate     = "phaseDate"
    static let foodLog       = "foodLog"
}
```

**5b.** Add the `foodLog` published property after `phaseFlags` (after line 49):

```swift
@Published private(set) var foodLog: [FoodEntry] {
    didSet {
        if let data = try? JSONEncoder().encode(foodLog) {
            defaults.set(data, forKey: Keys.foodLog)
        }
    }
}
```

**5c.** Load `foodLog` in `init` (after the `phaseFlags` block, before the closing `}`):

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
    if let data = defaults.data(forKey: Keys.foodLog),
       let log = try? JSONDecoder().decode([FoodEntry].self, from: data) {
        foodLog = log
    } else {
        foodLog = []
    }
}
```

**5d.** Add `appendFoodLog` to the Public API section (after `unmarkPhaseComplete`):

```swift
func appendFoodLog(_ food: String) {
    foodLog.append(FoodEntry(food: food, time: Date()))
}
```

**5e.** Add `foodLog` reset to `resetPhasesIfNewDay()`:

```swift
func resetPhasesIfNewDay() {
    if let date = phaseDate, Calendar.current.isDateInToday(date) { return }
    phaseFlags = PhaseFlags()
    foodLog = []
    phaseDate = Date()
}
```

- [ ] **Step 6: Run all tests — 4 new food log tests + 33 existing = 37 total**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EweningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  2>&1 | grep -E "(Test Suite 'All tests'|passed|failed)"
```

Expected: `Test Suite 'All tests' passed` — 37 tests.

- [ ] **Step 7: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add FoodEntry.swift StreakStore.swift EveningWatchTests/StreakStoreTests.swift EveningWatch.xcodeproj
git commit -m "feat: add FoodEntry and StreakStore food log"
```

---

### Task 2: ClaudeService — add `fetchFoodGuidance`

**Files:**
- Modify: `ClaudeService.swift`

Add the following method to the `ClaudeService` actor, after `fetchPuzzles` and before `// MARK: - Private helpers`:

- [ ] **Step 1: Add `fetchFoodGuidance` to `ClaudeService.swift`**

```swift
func fetchFoodGuidance(food: String, log: [FoodEntry]) async throws -> String {
    let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    let logText = log.isEmpty
        ? "none"
        : log.map { "- \(timeFormatter.string(from: $0.time)): \($0.food)" }.joined(separator: "\n")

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
```

- [ ] **Step 2: Build to verify it compiles**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add ClaudeService.swift
git commit -m "feat: add ClaudeService.fetchFoodGuidance"
```

---

### Task 3: SOSViewModel — new steps and methods

**Files:**
- Modify: `SOSViewModel.swift`

- [ ] **Step 1: Add three new cases to `SOSStep`**

Replace the `SOSStep` enum (lines 6–11) with:

```swift
enum SOSStep {
    case hungerCheck
    case trigger
    case foodEntry
    case foodGuidance
    case intervention
    case timedOut
    case won
}
```

- [ ] **Step 2: Change the initial step and add new published properties**

Change line 17:
```swift
// Before:
@Published var step: SOSStep = .trigger

// After:
@Published var step: SOSStep = .hungerCheck
```

Add these three properties after `@Published var totalAnswered: Int = 0` (after line 27):

```swift
@Published var foodInput: String = ""
@Published var foodGuidanceMessage: String = ""
@Published var isLoadingFoodGuidance: Bool = false
```

- [ ] **Step 3: Add the four new action methods**

Add these methods to the `// MARK: - Actions` section, before `startIntervention()`:

```swift
func answerHungry(_ hungry: Bool) {
    step = hungry ? .foodEntry : .trigger
}

func submitFood() {
    let trimmed = foodInput.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty else { return }
    let priorLog = store.foodLog     // capture before appending
    store.appendFoodLog(trimmed)
    isLoadingFoodGuidance = true
    step = .foodGuidance

    Task {
        let result = try? await ClaudeService.shared.fetchFoodGuidance(
            food: trimmed,
            log: priorLog
        )
        foodGuidanceMessage = result ?? "Take a breath before you reach for that. Will you feel good about this in the morning?"
        isLoadingFoodGuidance = false
    }
}

func changedMind() {
    selectedTrigger = "Still Hungry"
    foodInput = ""
    foodGuidanceMessage = ""
    startIntervention()
}

func acceptFood() {
    step = .hungerCheck
    foodInput = ""
    foodGuidanceMessage = ""
}
```

- [ ] **Step 4: Build to verify it compiles**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add SOSViewModel.swift
git commit -m "feat: add hunger check flow to SOSViewModel"
```

---

### Task 4: SOSView — new step views

**Files:**
- Modify: `SOSView.swift`

- [ ] **Step 1: Wire new cases into the `switch vm.step` block**

Replace the `switch` in `body` (lines 15–21) with:

```swift
switch vm.step {
case .hungerCheck:  hungerCheckStep
case .trigger:      triggerStep
case .foodEntry:    foodEntryStep
case .foodGuidance: foodGuidanceStep
case .intervention: interventionStep
case .timedOut:     timedOutStep
case .won:          wonStep
}
```

- [ ] **Step 2: Add `hungerCheckStep` after the `// MARK: - Step 1: Trigger picker` comment (insert before `triggerStep`)**

```swift
// MARK: - Step 0: Hunger check

private var hungerCheckStep: some View {
    VStack(spacing: 24) {
        Spacer()

        Text("Are you hungry right now?")
            .font(.title2.bold())
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)

        VStack(spacing: 12) {
            Button {
                vm.answerHungry(true)
            } label: {
                Text("Yes, I'm hungry")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .accessibilityLabel("Yes, I'm hungry")

            Button {
                vm.answerHungry(false)
            } label: {
                Text("No, not really")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .accessibilityLabel("No, not really hungry")
        }
        .padding(.horizontal, 20)

        Spacer()
    }
}
```

- [ ] **Step 3: Add `foodEntryStep` after `triggerStep`**

```swift
// MARK: - Step 1b: Food entry (hungry path)

private var foodEntryStep: some View {
    VStack(spacing: 24) {
        Spacer()

        Text("What are you going to eat?")
            .font(.title2.bold())
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)

        TextField("e.g. a bowl of cereal", text: $vm.foodInput)
            .font(.body)
            .foregroundStyle(.white)
            .padding(16)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 20)

        Button {
            vm.submitFood()
        } label: {
            Text("Get guidance")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    vm.foodInput.trimmingCharacters(in: .whitespaces).isEmpty
                        ? Color.gray.opacity(0.3)
                        : Color.white.opacity(0.15)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(vm.foodInput.trimmingCharacters(in: .whitespaces).isEmpty)
        .padding(.horizontal, 20)
        .accessibilityLabel("Get guidance on what you're about to eat")

        Spacer()
    }
}
```

- [ ] **Step 4: Add `foodGuidanceStep` after `foodEntryStep`**

```swift
// MARK: - Step 1c: Food guidance (hungry path)

private var foodGuidanceStep: some View {
    VStack(spacing: 20) {
        Spacer()

        Group {
            if vm.isLoadingFoodGuidance {
                HStack {
                    ProgressView()
                        .tint(.white)
                    Text("Thinking…")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                Text(vm.foodGuidanceMessage)
                    .font(.body)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
        .padding(.horizontal, 20)

        if !vm.isLoadingFoodGuidance {
            VStack(spacing: 12) {
                Button {
                    vm.changedMind()
                } label: {
                    Text("I changed my mind.")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("I changed my mind — start distraction")

                Button {
                    vm.acceptFood()
                    dismiss()
                } label: {
                    Text("It's ok.")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("It's ok — go back to home screen")
            }
            .padding(.horizontal, 20)
        }

        Spacer()
    }
}
```

- [ ] **Step 5: Build and run full test suite**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  2>&1 | grep -E "(Test Suite 'All tests'|passed|failed)"
```

Expected: `Test Suite 'All tests' passed` — 37 tests.

- [ ] **Step 6: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add SOSView.swift
git commit -m "feat: add hunger check, food entry, and food guidance screens"
```
