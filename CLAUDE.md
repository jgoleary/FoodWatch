# Evening Watch — CLAUDE.md

This file provides guidance to Claude Code when working on the Evening Watch iOS app.

## What this app does

Evening Watch is a personal evening accountability app that helps the user close the kitchen early, transition to the piano around 10 PM, and get to bed by 11 PM. It includes:

- A 5-phase evening timeline: kitchen closed → brush teeth → couch time → piano → in bed
- Local notifications at 9 PM (kitchen), 9:10 PM (brush teeth), 10 PM (piano nudge), 11 PM (bed check)
- A persistent streak counter (clean nights in a row)
- An SOS "I'm about to snack" screen with:
  - A trigger selector (boredom, stress, habit, still hungry)
  - A real-time Claude API message personalized to streak, time, and trigger
  - A rotating word puzzle distraction task
  - A 3-minute countdown

## Tech stack

- SwiftUI, iOS 17+
- No storyboards, no UIKit unless unavoidable
- `UNUserNotificationCenter` for local notifications
- `UserDefaults` for streak and phase state (no CoreData needed at this stage)
- Anthropic API (`/v1/messages`) for SOS messages — key stored in `Secrets.swift` (gitignored)
- No third-party dependencies

## Architecture

Use MVVM. One `ViewModel` per major screen. Keep views thin.

- `EveningWatchApp.swift` — entry point, sets up notification permissions
- `HomeView.swift` + `HomeViewModel.swift` — phase timeline, streak, SOS button
- `SOSView.swift` + `SOSViewModel.swift` — trigger picker, Claude message, puzzle, timer
- `NotificationManager.swift` — schedules and handles all local notifications
- `StreakStore.swift` — reads/writes streak and nightly state to UserDefaults
- `ClaudeService.swift` — wraps the Anthropic API call, takes context, returns String
- `PuzzleBank.swift` — static array of word puzzles with question, options, answer index, explanation
- `Secrets.swift` — contains `anthropicAPIKey` constant (this file is gitignored)

## Coding standards

- Use `async/await` throughout — no completion handlers
- Use `@MainActor` on ViewModels
- SF Symbols for all icons
- Accessibility: all interactive elements have `.accessibilityLabel`
- Never modify `.pbxproj` directly — create files and tell me to add them to Xcode manually
- Dark mode first — the app should look best in dark mode

## Phase logic

The evening has 5 phases tracked in `UserDefaults`:

1. `kitchenClosed` (Bool) — user confirms at ~9 PM
2. `teethBrushed` (Bool) — user confirms at ~9:10 PM
3. `laptopLocked` (Bool) — set at 10 PM, also triggers Focus/notification
4. `atPiano` (Bool) — user confirms when they sit down
5. `inBed` (Bool) — final check-in, marks night as clean if no slip logged

A night is "clean" if `inBed == true && slipLogged == false`.
Streak increments by 1 each clean night, resets to 0 on a slip.
All phase flags reset at 6 AM the next day.

## Claude API prompt template (SOS screen)

Use this structure in `ClaudeService.swift`:

```
You are the Evening Watch app's accountability coach. The user is about to snack late at night.

Context:
- Current time: [HH:MM]
- Phase: [kitchen cleanup / brush teeth / couch / piano / wind-down]
- Clean streak: [N] nights
- Trigger: [user-selected trigger]

Write 3-4 sentences that:
1. Acknowledge their streak and affirm they are strong enough to get through this
2. Name the real cost of eating: a few minutes of relief, then feeling physically and emotionally worse
3. Name the real reward of not eating: genuine pride and getting healthier over time
4. Feel personal and direct — not like a generic app notification

Tone: warm but firm. No bullet points. No lists. Speak directly to them in second person.
```

Model: `claude-haiku-4-5-20251001` (fast, cheap, good enough for short motivational messages)
Max tokens: 300

## Notification schedule

All notifications are local (no server needed):

- 9:00 PM — "Time to close the kitchen. Clean up now while you have energy."
- 9:10 PM — "Go brush your teeth."
- 10:00 PM — "Laptop time is over. Go to the piano." (also suggest enabling Focus mode)
- 11:00 PM — "Are you in bed? Tap to close out tonight."
- If user doesn't respond to 10 PM nudge within 15 min — follow-up: "Still up there?"

## What NOT to do

- Do not add a calorie counter, food log, or anything that tracks what was eaten
- Do not add social features or sharing
- Do not add a "cheat day" or skip mechanism — streaks reset on slips, period
- Do not use SwiftData or CoreData — UserDefaults is sufficient for now
- Do not add onboarding beyond notification permission request
