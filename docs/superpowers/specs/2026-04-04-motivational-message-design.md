# Motivational Message Improvement — Design Spec

**Date:** 2026-04-04

## Problem

The current SOS message is hokey and repetitive. The prompt forces a rigid 3-part formula (acknowledge streak → name cost → name reward) and uses a generic "accountability coach" persona, producing the same shape of message every session.

## Goal

Messages should feel human and varied. No two sessions should feel like the same template.

## Approach

Two changes to `buildPrompt()` in `ClaudeService.swift`:

1. **Angle injection** — pick a random angle from a static array before building the prompt. The angle tells Claude what perspective to take this session.
2. **Rewritten prompt** — describe what the message should *feel* like rather than prescribing its structure sentence-by-sentence.

## Changes

### Single file: `ClaudeService.swift`

**Add a private static angles array:**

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
```

**Replace `buildPrompt()` return value:**

```
You are the voice of Evening Watch, a late-night accountability app. The user is standing in their kitchen at [time], about to eat something they don't want to eat.

Context:
- Clean streak: [N] nights
- Trigger: [trigger]
- Phase: [phase]

Approach: [angles.randomElement()!]

Write 2-4 sentences. Rules:
- No opening that leads with the streak count ("You've made it X nights" as an opener is forbidden)
- No bullet points, no lists, no em-dashes
- Don't summarize what you're about to say — just say it
- Don't sound like an app notification or a self-help book
- Second person, present tense, human voice
```

## What Doesn't Change

- Model (`claude-haiku-4-5-20251001`), max tokens (300), API call pattern — all unchanged
- `fetchSOSMessage` signature — unchanged
- No UI changes

## Testing

No automated tests — message quality is subjective and the API is not mocked. Manual verification: trigger the SOS screen several times and confirm:
- Messages don't all open the same way
- No em-dashes
- Doesn't read like a template

## File Summary

| File | Change |
|------|--------|
| `ClaudeService.swift` | Add `angles` array, rewrite `buildPrompt()` return string |
