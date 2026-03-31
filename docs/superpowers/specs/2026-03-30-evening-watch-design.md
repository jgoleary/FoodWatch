# Evening Watch — Design Spec
_Date: 2026-03-30_

## Overview

Evening Watch is a personal iOS accountability app that helps the user close the kitchen by 9 PM, transition to piano around 10 PM, and get to bed by 11 PM. It tracks a clean-night streak and provides an SOS intervention flow when the urge to snack arises.

---

## Architecture

- **SwiftUI only**, iOS 17+, no UIKit, no third-party packages
- **MVVM**: one ViewModel per major screen, views stay thin
- **Root**: `EveningWatchApp.swift` presents `HomeView` directly — no `ContentView` wrapper needed
- **SOS presentation**: `SOSView` appears as a `.fullScreenCover` over `HomeView` to preserve the dark immersive feel
- **No NavigationStack** — SOS steps are driven by internal ViewModel state, not navigation pushes

---

## Data Layer — `StreakStore`

A `final class ObservableObject` singleton backed by `UserDefaults`.

**Stored values:**
- `streak: Int`
- `lastCleanDate: Date?`
- `phaseFlags: PhaseFlags` — a `Codable` struct stored as a JSON blob

**`PhaseFlags` fields** (all `Bool`, default `false`):
- `kitchenClosed`, `teethBrushed`, `laptopLocked`, `atPiano`, `inBed`, `slipLogged`

**Key methods:**
- `markPhaseComplete(_ phase: Phase)` — sets the relevant flag
- `markSlip()` — sets `slipLogged = true`, resets streak to 0
- `closeOutNight()` — if `inBed && !slipLogged`, increments streak and saves `lastCleanDate`; resets all phase flags
- `resetPhasesIfNewDay()` — called on app launch; clears phase flags if they are stale (last clean date is not today)

All reads/writes are synchronous UserDefaults calls. No async I/O.

---

## Services

### `ClaudeService` (actor)

A Swift `actor` (not a class) to prevent concurrent request interleaving from rapid SOS taps.

- Uses `URLSession.shared` with `async/await`
- POSTs to `https://api.anthropic.com/v1/messages`
- API key sourced from `Secrets.apiKey`
- Model: `claude-haiku-4-5-20251001`, max tokens: 300
- Decodes standard Anthropic response envelope
- Throws typed errors for network failure and non-200 HTTP status

**Method:**
```swift
func fetchSOSMessage(streak: Int, trigger: String, phase: String) async throws -> String
```

### `NotificationManager` (singleton)

A `final class` singleton.

- `scheduleNightly()` — removes all pending notifications, then schedules 4 fresh ones (idempotent)
- `cancelAll()` — removes all pending and delivered notifications
- `reschedule()` — alias for `scheduleNightly()`

**Notification schedule:**
| Time | Identifier | Message |
|------|-----------|---------|
| 9:00 PM | `kitchen` | "Time to close the kitchen. Clean up now while you have energy." |
| 9:10 PM | `teethBrushed` | "Go brush your teeth." |
| 10:00 PM | `piano` | "Laptop time is over. Go to the piano." |
| 10:15 PM | `pianoFollowUp` | "Still up there?" |
| 11:00 PM | `bed` | "Are you in bed? Tap to close out tonight." |

The `pianoFollowUp` notification has a distinct identifier so it can be independently cancelled when the user confirms the `atPiano` phase.

---

## Home Screen — `HomeView` + `HomeViewModel`

### `HomeViewModel` (@MainActor ObservableObject)

- Reads `streak` and `phases` from `StreakStore.shared`
- `currentPhase: EveningPhase` — computed from time of day and phase flags
- `phaseItems: [PhaseItem]` — array of `(icon: String, name: String, time: String, status: PhaseStatus)` for the timeline
- `confirmPhase(_ phase: Phase)` — calls `StreakStore.markPhaseComplete`, triggers haptic feedback (`.medium` impact)
- `showSOS: Bool` — controls `.fullScreenCover` presentation

### `HomeView`

- Background: `#0F0E0C`
- **Date header** — current date, subdued style
- **Streak card** — large number, "nights clean" label below
- **Phase timeline** — 5 rows; each shows SF Symbol icon, phase name, target time, and status (done/active/pending). Single tap on a row calls `confirmPhase`. No confirmation dialog.
- **SOS button** — prominent red button at bottom: "I'm about to snack"
- **Footer** — "Reddit + YouTube lock at 10:00 PM · bed by 11:00 PM"

---

## SOS Flow — `SOSView` + `SOSViewModel`

### `SOSViewModel` (@MainActor ObservableObject)

**Step enum:**
```swift
enum SOSStep {
    case trigger
    case intervention
    case timedOut
    case won
}
```

**State:**
- `step: SOSStep` — drives which view section renders
- `selectedTrigger: String?`
- `claudeMessage: String`
- `isLoadingMessage: Bool`
- `puzzles: [Puzzle]` — shuffled copy of `PuzzleBank.all`
- `puzzleIndex: Int`
- `currentPuzzle: Puzzle` — computed from index
- `puzzleAnswered: Bool`, `selectedAnswer: Int?`
- `secondsRemaining: Int` — counts down from 180
- `timerTask: Task<Void, Never>?` — stored for cancellation on deinit

**Methods:**
- `startIntervention()` — advances to `.intervention`, fires Claude fetch and timer concurrently
- `selectAnswer(_ index: Int)` — validates answer, sets feedback state
- `nextPuzzle()` — advances index, wraps around when exhausted
- `markSurvived()` — calls `StreakStore.shared.closeOutNight()`, advances to `.won`
- `markSlip()` — calls `StreakStore.shared.markSlip()`, dismisses SOS

**Timer behavior:** When `secondsRemaining` reaches 0, step advances to `.timedOut` (not `.won`).

### `SOSView`

A single view that switches on `viewModel.step`:

1. **`.trigger`** — 4 tappable trigger rows (Boredom, Stress, Habit, Still Hungry). "Start" button enabled only after selection.
2. **`.intervention`** — Claude message card + puzzle card with answer options + 3-minute countdown progress bar. "I didn't snack" button at bottom.
3. **`.timedOut`** — "Time's up — did you make it?" with two buttons: "I didn't snack" and "I slipped".
4. **`.won`** — current streak number + one-sentence affirmation.

---

## `PuzzleBank`

A `struct` with `static let all: [Puzzle]`. Minimum 12 puzzles across three categories:
- Vocabulary (define or use a word correctly)
- Analogies (A is to B as C is to ?)
- Odd-one-out (which word doesn't belong)

Each `Puzzle`:
```swift
struct Puzzle {
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}
```

---

## File Manifest

| File | Purpose |
|------|---------|
| `EveningWatchApp.swift` | Entry point; requests notification auth; calls `scheduleNightly()` and `resetPhasesIfNewDay()` |
| `StreakStore.swift` | UserDefaults-backed data layer |
| `NotificationManager.swift` | Schedules/cancels local notifications |
| `ClaudeService.swift` | Anthropic API actor |
| `PuzzleBank.swift` | Static puzzle data |
| `HomeViewModel.swift` | Home screen logic |
| `HomeView.swift` | Home screen UI |
| `SOSViewModel.swift` | SOS intervention logic |
| `SOSView.swift` | SOS intervention UI |
| `Secrets.swift.template` | API key template (Secrets.swift is gitignored) |
| `.gitignore` | Excludes Secrets.swift, *.xcuserstate, .DS_Store |

---

## Constraints

- `async/await` throughout — no completion handlers
- `@MainActor` on all ViewModels
- SF Symbols for all icons
- All interactive elements have `.accessibilityLabel`
- Dark mode first
- No `.pbxproj` modifications — user adds files to Xcode target manually
