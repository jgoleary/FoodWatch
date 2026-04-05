# Motivational Message Improvement Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the rigid 3-part SOS prompt with a varied, human-sounding message that picks a random angle each session.

**Architecture:** Add a private static `angles` array to `ClaudeService` and rewrite `buildPrompt()` to inject a randomly selected angle. No other files change.

**Tech Stack:** Swift, `ClaudeService` actor, `claude-haiku-4-5-20251001`

---

## File Map

| File | Change |
|------|--------|
| `ClaudeService.swift` | Add `angles` static array; rewrite `buildPrompt()` return string |

---

### Task 1: Rewrite buildPrompt with angle injection

**Files:**
- Modify: `ClaudeService.swift:110-134`

This is a pure prompt engineering change — no new types, no API changes, no tests (message quality is subjective).

- [ ] **Step 1: Read the current file**

```bash
cat -n /Users/jgoleary/evening-watch/ClaudeService.swift
```

Confirm `buildPrompt` runs from line 110 to 134 (the closing `}` of the method), followed by the closing `}` of the actor at line 135.

- [ ] **Step 2: Replace `buildPrompt` with the new implementation**

Replace lines 110–134 of `ClaudeService.swift` with the following (keep everything before and after unchanged):

```swift
    private static let angles: [String] = [
        "Zoom out. Write about who they're becoming over weeks and months — not about tonight specifically.",
        "Be direct. Name exactly what's happening: the craving, what's driving it, and what giving in actually costs.",
        "Be curious. Invite them to notice what they're really looking for right now — and whether food will actually give it to them.",
        "Make the streak feel real. They're close to something they've earned. Make it feel stupid to lose it over a craving that'll pass in ten minutes.",
        "Acknowledge it's hard. It's late, they're tired, and the fact they opened this app says something. Build on that.",
        "Challenge them. They're more capable than they're giving themselves credit for right now. Say so.",
        "Focus on tomorrow morning. Describe the specific feeling of waking up having held the line — and contrast it with the alternative.",
    ]

    private func buildPrompt(streak: Int, trigger: String, phase: String) -> String {
        let timeString: String = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f.string(from: Date())
        }()

        let angle = ClaudeService.angles.randomElement()!

        return """
        You are the voice of Evening Watch, a late-night accountability app. The user is standing in their kitchen at \(timeString), about to eat something they don't want to eat.

        Context:
        - Clean streak: \(streak) nights
        - Trigger: \(trigger)
        - Phase: \(phase)

        Approach: \(angle)

        Write 2-4 sentences. Rules:
        - No opening that leads with the streak count ("You've made it X nights" as an opener is forbidden)
        - No bullet points, no lists, no em-dashes
        - Don't summarize what you're about to say — just say it
        - Don't sound like an app notification or a self-help book
        - Second person, present tense, human voice
        """
    }
```

- [ ] **Step 3: Build to verify it compiles**

```bash
xcodebuild build \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatch \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | tail -3
```

If `iPhone 16` is not available, list simulators with:
```bash
xcrun simctl list devices available | grep iPhone
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Run the test suite to confirm nothing is broken**

```bash
xcodebuild test \
  -project /Users/jgoleary/evening-watch/EveningWatch.xcodeproj \
  -scheme EveningWatchTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  2>&1 | grep -E "(Test Suite 'All tests'|passed|failed)"
```

Expected: `Test Suite 'All tests' passed` — 33 tests.

- [ ] **Step 5: Commit**

```bash
cd /Users/jgoleary/evening-watch
git add ClaudeService.swift
git commit -m "feat: varied SOS messages via angle injection"
```
