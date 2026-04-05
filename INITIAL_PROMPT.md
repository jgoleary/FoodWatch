# Evening Watch — Initial Claude Code Prompt

Paste this into Claude Code after opening the project folder.

---

I've created a new SwiftUI iOS project in Xcode called EveningWatch targeting iOS 17+. The project currently has only the default files Xcode generates. I need you to scaffold the full app according to CLAUDE.md.

Please do the following in order:

## Step 1 — Create all Swift files

Create the following files (do NOT modify the .pbxproj — I'll add them to Xcode manually):

**EveningWatchApp.swift** — replace the default entry point. On launch, request UNUserNotificationCenter authorization and call NotificationManager.shared.scheduleNightly().

**StreakStore.swift** — a class that reads/writes to UserDefaults:
- `streak: Int` — number of consecutive clean nights
- `lastCleanDate: Date?` — date of last clean night
- `phaseFlags: PhaseFlags` — a Codable struct with kitchenClosed, laptopLocked, atPiano, inBed, slipLogged (all Bool, default false)
- `markPhaseComplete(_ phase: Phase)` — sets the relevant flag
- `markSlip()` — sets slipLogged = true, resets streak to 0
- `closeOutNight()` — if inBed && !slipLogged, increments streak and saves lastCleanDate. Resets all phase flags.
- `resetPhasesIfNewDay()` — call on app launch; if lastCleanDate is not today and phase flags are stale, reset them.

**NotificationManager.swift** — a singleton that schedules 4 nightly local notifications (8 PM, 10 PM, 10:15 PM follow-up, 11 PM) with the exact text from CLAUDE.md. Include a `cancelAll()` and `reschedule()` method.

**ClaudeService.swift** — an actor with one method:
```swift
func fetchSOSMessage(streak: Int, trigger: String, phase: String) async throws -> String
```
Uses URLSession to POST to https://api.anthropic.com/v1/messages with the prompt template from CLAUDE.md. API key comes from `Secrets.apiKey`. Decodes the response and returns the message text.

**PuzzleBank.swift** — a struct with a static `all: [Puzzle]` array. A `Puzzle` has: `question: String`, `options: [String]`, `correctIndex: Int`, `explanation: String`. Include at least 12 word puzzles covering vocabulary, analogies, and odd-one-out questions. Make them genuinely engaging, not trivial.

**HomeViewModel.swift** — @MainActor ObservableObject. Exposes:
- `streak`, `phases` from StreakStore
- `currentPhase: EveningPhase` — computed from time of day and phase flags
- `phaseItems: [PhaseItem]` — array of (icon, name, time, status) for the timeline
- `confirmPhase(_ phase: Phase)` — calls StreakStore and triggers haptic feedback

**HomeView.swift** — SwiftUI view. Dark background (#0F0E0C). Shows:
- Date header
- Streak card (large number, "nights clean")
- Phase timeline (4 rows, each showing icon, name, time, done/active/pending state)
- Prominent red "I'm about to snack" SOS button at the bottom
- Footer: "Reddit + YouTube lock at 10:00 PM · bed by 11:00 PM"

**SOSViewModel.swift** — @MainActor ObservableObject. Manages:
- `selectedTrigger: String?`
- `claudeMessage: String` — fetched async on startIntervention()
- `isLoadingMessage: Bool`
- `currentPuzzle: Puzzle`
- `puzzleAnswered: Bool`, `selectedAnswer: Int?`
- `secondsRemaining: Int` — counts down from 180, drives a timer
- `phase: String` — computed from current time
- `func startIntervention()` — fetches Claude message, shuffles puzzles, starts timer
- `func selectAnswer(_ index: Int)` — validates, sets feedback
- `func nextPuzzle()`
- `func markSurvived()` — logs clean outcome to StreakStore

**SOSView.swift** — SwiftUI view. Three sequential steps:
1. Trigger picker (4 options as tappable rows) + "start" button that enables after selection
2. Intervention screen: Claude message card + puzzle card with 3-min timer bar + "I didn't snack" button
3. Win screen: streak number + one sentence summary

## Step 2 — Create Secrets.swift template

Create `Secrets.swift.template` (not `Secrets.swift` — the real one stays out of git):
```swift
// Copy this to Secrets.swift and add your key. Never commit Secrets.swift.
enum Secrets {
    static let apiKey = "YOUR_ANTHROPIC_API_KEY_HERE"
}
```

Also create a `.gitignore` entry: add `Secrets.swift` and `*.xcuserstate` and `.DS_Store`.

## Step 3 — Tell me what to do in Xcode

After creating all files, give me a numbered list of exactly what I need to do manually in Xcode:
- Which files to add to the target
- How to add the `anthropic-version` header to Info.plist or configure App Transport Security if needed
- Anything else Xcode requires

## Constraints

- SwiftUI only, no UIKit
- async/await throughout, no completion handlers
- No third-party packages
- Dark mode first
- Do not touch .pbxproj
