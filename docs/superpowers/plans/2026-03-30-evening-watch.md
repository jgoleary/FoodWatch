# Evening Watch Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Scaffold all Swift source files for the Evening Watch iOS app — a personal evening accountability app with phase tracking, streak counting, local notifications, and a Claude-powered SOS intervention flow.

**Architecture:** SwiftUI MVVM app with no third-party dependencies. `StreakStore` (singleton ObservableObject) owns all persisted state via UserDefaults. `SOSView` is presented as a `.fullScreenCover` over `HomeView`; SOS steps are driven by an enum on `SOSViewModel`, not navigation pushes.

**Tech Stack:** SwiftUI (iOS 17+), `UNUserNotificationCenter`, `URLSession` + Anthropic API (`claude-haiku-4-5-20251001`), `UserDefaults`, `async/await` throughout.

> **Note on testing:** These are SwiftUI source files compiled by Xcode. There is no CLI test runner — verification steps are "Build in Xcode (⌘B)". After each task, add the new file(s) to the Xcode target and confirm a clean build before moving on.

---

## File Map

| File | Responsibility |
|------|---------------|
| `.gitignore` | Exclude secrets and Xcode noise |
| `Secrets.swift.template` | API key template |
| `StreakStore.swift` | `Phase` enum, `PhaseFlags`, all UserDefaults persistence |
| `NotificationManager.swift` | Schedule/cancel 5 nightly local notifications |
| `ClaudeService.swift` | Actor that POSTs to Anthropic API and returns message text |
| `PuzzleBank.swift` | `Puzzle` struct + 13 static puzzles |
| `HomeViewModel.swift` | `PhaseItem`, `PhaseStatus`, phase logic, haptic trigger |
| `HomeView.swift` | Dark home screen: streak card, phase timeline, SOS button |
| `SOSViewModel.swift` | `SOSStep` enum, timer Task, Claude fetch, puzzle cycling |
| `SOSView.swift` | Full-screen SOS flow: 4 steps driven by SOSStep |
| `EveningWatchApp.swift` | Entry point: notification auth + `resetPhasesIfNewDay` |

---

## Task 1: Scaffolding

**Files:**
- Create: `.gitignore`
- Create: `Secrets.swift.template`

- [ ] **Step 1: Create `.gitignore`**

```
Secrets.swift
*.xcuserstate
.DS_Store
```

- [ ] **Step 2: Create `Secrets.swift.template`**

```swift
// Copy this file to Secrets.swift and fill in your key.
// Never commit Secrets.swift — it is listed in .gitignore.
enum Secrets {
    static let apiKey = "YOUR_ANTHROPIC_API_KEY_HERE"
}
```

- [ ] **Step 3: Copy template to create real Secrets.swift**

```bash
cp Secrets.swift.template Secrets.swift
```

Open `Secrets.swift` and replace `YOUR_ANTHROPIC_API_KEY_HERE` with your real Anthropic API key.

- [ ] **Step 4: Commit**

```bash
git init
git add .gitignore Secrets.swift.template docs/
git commit -m "chore: project scaffolding, gitignore, secrets template, and design docs"
```

---

## Task 2: StreakStore

**Files:**
- Create: `StreakStore.swift`

- [ ] **Step 1: Create `StreakStore.swift`**

```swift
import Foundation

// MARK: - Phase enum

enum Phase: String, CaseIterable, Codable {
    case kitchenClosed
    case teethBrushed
    case laptopLocked
    case atPiano
    case inBed
}

// MARK: - PhaseFlags

struct PhaseFlags: Codable, Equatable {
    var kitchenClosed: Bool = false
    var teethBrushed: Bool = false
    var laptopLocked: Bool = false
    var atPiano: Bool = false
    var inBed: Bool = false
    var slipLogged: Bool = false
}

// MARK: - StreakStore

final class StreakStore: ObservableObject {
    static let shared = StreakStore()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let streak = "streak"
        static let lastCleanDate = "lastCleanDate"
        static let phaseFlags = "phaseFlags"
        static let phaseDate = "phaseDate"
    }

    @Published private(set) var streak: Int {
        didSet { defaults.set(streak, forKey: Keys.streak) }
    }

    @Published private(set) var phaseFlags: PhaseFlags {
        didSet {
            if let data = try? JSONEncoder().encode(phaseFlags) {
                defaults.set(data, forKey: Keys.phaseFlags)
            }
        }
    }

    private(set) var lastCleanDate: Date? {
        get { defaults.object(forKey: Keys.lastCleanDate) as? Date }
        set { defaults.set(newValue, forKey: Keys.lastCleanDate) }
    }

    /// Date the current phase session was started — used to detect new days.
    private var phaseDate: Date? {
        get { defaults.object(forKey: Keys.phaseDate) as? Date }
        set { defaults.set(newValue, forKey: Keys.phaseDate) }
    }

    private init() {
        streak = defaults.integer(forKey: Keys.streak)
        if let data = defaults.data(forKey: Keys.phaseFlags),
           let flags = try? JSONDecoder().decode(PhaseFlags.self, from: data) {
            phaseFlags = flags
        } else {
            phaseFlags = PhaseFlags()
        }
    }

    // MARK: - Public API

    func markPhaseComplete(_ phase: Phase) {
        switch phase {
        case .kitchenClosed:  phaseFlags.kitchenClosed = true
        case .teethBrushed:   phaseFlags.teethBrushed = true
        case .laptopLocked:   phaseFlags.laptopLocked = true
        case .atPiano:
            phaseFlags.atPiano = true
            NotificationManager.shared.cancelPianoFollowUp()
        case .inBed:          phaseFlags.inBed = true
        }
    }

    func markSlip() {
        phaseFlags.slipLogged = true
        streak = 0
    }

    /// Call when the user confirms they are in bed. If no slip was logged,
    /// increments streak, saves clean date, and resets all phase flags.
    func closeOutNight() {
        guard phaseFlags.inBed && !phaseFlags.slipLogged else { return }
        streak += 1
        lastCleanDate = Date()
        phaseFlags = PhaseFlags()
        phaseDate = Date()
    }

    /// Call on every app launch. Resets phase flags if it is a new calendar day.
    func resetPhasesIfNewDay() {
        if let date = phaseDate, Calendar.current.isDateInToday(date) { return }
        phaseFlags = PhaseFlags()
        phaseDate = Date()
    }
}
```

- [ ] **Step 2: Add `StreakStore.swift` to the Xcode target, then build (⌘B)**

Expected: Clean build, no errors.

- [ ] **Step 3: Commit**

```bash
git add StreakStore.swift
git commit -m "feat: add StreakStore with Phase enum, PhaseFlags, streak and phase persistence"
```

---

## Task 3: NotificationManager

**Files:**
- Create: `NotificationManager.swift`

- [ ] **Step 1: Create `NotificationManager.swift`**

```swift
import UserNotifications

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    private struct Spec {
        let id: String
        let hour: Int
        let minute: Int
        let body: String
    }

    private let schedule: [Spec] = [
        Spec(id: "kitchen",        hour: 21, minute: 0,  body: "Time to close the kitchen. Clean up now while you have energy."),
        Spec(id: "teethBrushed",   hour: 21, minute: 10, body: "Go brush your teeth."),
        Spec(id: "piano",          hour: 22, minute: 0,  body: "Laptop time is over. Go to the piano."),
        Spec(id: "pianoFollowUp",  hour: 22, minute: 15, body: "Still up there?"),
        Spec(id: "bed",            hour: 23, minute: 0,  body: "Are you in bed? Tap to close out tonight.")
    ]

    func scheduleNightly() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        for spec in schedule {
            let content = UNMutableNotificationContent()
            content.body = spec.body
            content.sound = .default

            var components = DateComponents()
            components.hour = spec.hour
            components.minute = spec.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(identifier: spec.id, content: content, trigger: trigger)
            center.add(request)
        }
    }

    func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    func reschedule() {
        scheduleNightly()
    }

    func cancelPianoFollowUp() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["pianoFollowUp"])
    }
}
```

- [ ] **Step 2: Add `NotificationManager.swift` to the Xcode target, then build (⌘B)**

Expected: Clean build, no errors.

- [ ] **Step 3: Commit**

```bash
git add NotificationManager.swift
git commit -m "feat: add NotificationManager with 5 nightly local notifications"
```

---

## Task 4: ClaudeService

**Files:**
- Create: `ClaudeService.swift`

- [ ] **Step 1: Create `ClaudeService.swift`**

```swift
import Foundation

enum ClaudeServiceError: LocalizedError {
    case httpError(Int)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .httpError(let code): return "API returned HTTP \(code)"
        case .emptyResponse:       return "API returned no content"
        }
    }
}

// MARK: - Private Codable types

private struct ClaudeRequest: Encodable {
    let model: String
    let max_tokens: Int
    let messages: [Message]

    struct Message: Encodable {
        let role: String
        let content: String
    }
}

private struct ClaudeResponse: Decodable {
    let content: [ContentBlock]

    struct ContentBlock: Decodable {
        let type: String
        let text: String?
    }
}

// MARK: - ClaudeService

actor ClaudeService {
    static let shared = ClaudeService()
    private init() {}

    func fetchSOSMessage(streak: Int, trigger: String, phase: String) async throws -> String {
        let prompt = buildPrompt(streak: streak, trigger: trigger, phase: phase)

        var urlRequest = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json",   forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(Secrets.apiKey,        forHTTPHeaderField: "x-api-key")
        urlRequest.setValue("2023-06-01",          forHTTPHeaderField: "anthropic-version")

        let body = ClaudeRequest(
            model: "claude-haiku-4-5-20251001",
            max_tokens: 300,
            messages: [.init(role: "user", content: prompt)]
        )
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw ClaudeServiceError.httpError(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        guard let text = decoded.content.first(where: { $0.type == "text" })?.text else {
            throw ClaudeServiceError.emptyResponse
        }
        return text
    }

    // MARK: - Private helpers

    private func buildPrompt(streak: Int, trigger: String, phase: String) -> String {
        let timeString: String = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f.string(from: Date())
        }()

        return """
        You are the Evening Watch app's accountability coach. The user is about to snack late at night.

        Context:
        - Current time: \(timeString)
        - Phase: \(phase)
        - Clean streak: \(streak) nights
        - Trigger: \(trigger)

        Write 3-4 sentences that:
        1. Acknowledge their streak and affirm they are strong enough to get through this
        2. Name the real cost of eating: a few minutes of relief, then feeling physically and emotionally worse
        3. Name the real reward of not eating: genuine pride and getting healthier over time
        4. Feel personal and direct — not like a generic app notification

        Tone: warm but firm. No bullet points. No lists. Speak directly to them in second person.
        """
    }
}
```

- [ ] **Step 2: Add `ClaudeService.swift` to the Xcode target, then build (⌘B)**

Expected: Clean build, no errors. (`Secrets.apiKey` is resolved because you added `Secrets.swift` in Task 1.)

- [ ] **Step 3: Commit**

```bash
git add ClaudeService.swift
git commit -m "feat: add ClaudeService actor for Anthropic API calls"
```

---

## Task 5: PuzzleBank

**Files:**
- Create: `PuzzleBank.swift`

- [ ] **Step 1: Create `PuzzleBank.swift`**

```swift
struct Puzzle {
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}

struct PuzzleBank {
    static let all: [Puzzle] = [

        // MARK: Vocabulary

        Puzzle(
            question: "What does 'ephemeral' mean?",
            options: ["Lasting forever", "Lasting a very short time", "Deeply meaningful", "Physically heavy"],
            correctIndex: 1,
            explanation: "Ephemeral means lasting for a very short time — much like a craving."
        ),
        Puzzle(
            question: "What does 'sanguine' mean?",
            options: ["Pessimistic", "Indifferent", "Optimistic", "Exhausted"],
            correctIndex: 2,
            explanation: "Sanguine means optimistic, especially in a difficult situation."
        ),
        Puzzle(
            question: "What does 'laconic' mean?",
            options: ["Using many words", "Using very few words", "Overly emotional", "Physically strong"],
            correctIndex: 1,
            explanation: "Laconic means using very few words — brief and to the point."
        ),
        Puzzle(
            question: "What does 'torpor' mean?",
            options: ["High energy", "Mental clarity", "Sluggish inactivity", "Sharp hunger"],
            correctIndex: 2,
            explanation: "Torpor is a state of sluggishness — often how late eating makes you feel the next morning."
        ),
        Puzzle(
            question: "What does 'stolid' mean?",
            options: ["Emotionally expressive", "Calm and not easily moved", "Physically solid", "Highly intelligent"],
            correctIndex: 1,
            explanation: "Stolid means calm, dependable, and not easily excited or upset."
        ),

        // MARK: Analogies

        Puzzle(
            question: "Composer is to symphony as architect is to ___",
            options: ["Brick", "Blueprint", "Building", "Hammer"],
            correctIndex: 2,
            explanation: "A composer creates a symphony; an architect creates a building."
        ),
        Puzzle(
            question: "Parched is to water as famished is to ___",
            options: ["Sleep", "Food", "Exercise", "Music"],
            correctIndex: 1,
            explanation: "Parched means desperately thirsty; famished means desperately hungry."
        ),
        Puzzle(
            question: "Novel is to chapter as album is to ___",
            options: ["Artist", "Melody", "Track", "Concert"],
            correctIndex: 2,
            explanation: "A novel is divided into chapters; an album is divided into tracks."
        ),
        Puzzle(
            question: "Rudder is to ship as ___ is to bicycle",
            options: ["Pedal", "Wheel", "Handlebar", "Chain"],
            correctIndex: 2,
            explanation: "A rudder steers a ship; handlebars steer a bicycle."
        ),
        Puzzle(
            question: "Prologue is to epilogue as introduction is to ___",
            options: ["Chapter", "Paragraph", "Conclusion", "Index"],
            correctIndex: 2,
            explanation: "A prologue comes before a story; an epilogue after. An introduction comes before an argument; a conclusion after."
        ),

        // MARK: Odd one out

        Puzzle(
            question: "Which word doesn't belong?",
            options: ["Sonnet", "Haiku", "Novel", "Limerick"],
            correctIndex: 2,
            explanation: "Sonnet, haiku, and limerick are all poetic forms. A novel is prose fiction."
        ),
        Puzzle(
            question: "Which word doesn't belong?",
            options: ["Oboe", "Clarinet", "Violin", "Bassoon"],
            correctIndex: 2,
            explanation: "Oboe, clarinet, and bassoon are woodwind instruments. Violin is a string instrument."
        ),
        Puzzle(
            question: "Which word doesn't belong?",
            options: ["Brooding", "Pensive", "Contemplative", "Impulsive"],
            correctIndex: 3,
            explanation: "Brooding, pensive, and contemplative all describe deep, reflective thought. Impulsive means acting without reflection."
        )
    ]
}
```

- [ ] **Step 2: Add `PuzzleBank.swift` to the Xcode target, then build (⌘B)**

Expected: Clean build, no errors.

- [ ] **Step 3: Commit**

```bash
git add PuzzleBank.swift
git commit -m "feat: add PuzzleBank with 13 vocabulary, analogy, and odd-one-out puzzles"
```

---

## Task 6: HomeViewModel

**Files:**
- Create: `HomeViewModel.swift`

- [ ] **Step 1: Create `HomeViewModel.swift`**

```swift
import SwiftUI

// MARK: - Supporting types

enum PhaseStatus {
    case done, active, pending
}

struct PhaseItem: Identifiable {
    var id: Phase { phase }
    let phase: Phase
    let icon: String
    let name: String
    let time: String
    let status: PhaseStatus
}

// MARK: - HomeViewModel

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var showSOS = false

    private let store: StreakStore

    init(store: StreakStore = .shared) {
        self.store = store
    }

    var streak: Int { store.streak }
    var phases: PhaseFlags { store.phaseFlags }

    /// The first incomplete phase — what the user should do next.
    var currentPhase: Phase {
        let f = store.phaseFlags
        if !f.kitchenClosed { return .kitchenClosed }
        if !f.teethBrushed  { return .teethBrushed  }
        if !f.laptopLocked  { return .laptopLocked  }
        if !f.atPiano       { return .atPiano       }
        return .inBed
    }

    var phaseItems: [PhaseItem] {
        let f = store.phaseFlags
        let current = currentPhase

        func status(for phase: Phase, isDone: Bool) -> PhaseStatus {
            if isDone { return .done }
            return phase == current ? .active : .pending
        }

        return [
            PhaseItem(phase: .kitchenClosed, icon: "fork.knife",           name: "Kitchen Closed", time: "9:00 PM",
                      status: status(for: .kitchenClosed, isDone: f.kitchenClosed)),
            PhaseItem(phase: .teethBrushed,  icon: "mouth.fill",           name: "Brush Teeth",    time: "9:10 PM",
                      status: status(for: .teethBrushed,  isDone: f.teethBrushed)),
            PhaseItem(phase: .laptopLocked,  icon: "laptopcomputer.slash", name: "Laptop Locked",  time: "10:00 PM",
                      status: status(for: .laptopLocked,  isDone: f.laptopLocked)),
            PhaseItem(phase: .atPiano,       icon: "pianokeys",            name: "At the Piano",   time: "10:00 PM",
                      status: status(for: .atPiano,       isDone: f.atPiano)),
            PhaseItem(phase: .inBed,         icon: "bed.double.fill",      name: "In Bed",         time: "11:00 PM",
                      status: status(for: .inBed,         isDone: f.inBed))
        ]
    }

    func confirmPhase(_ phase: Phase) {
        store.markPhaseComplete(phase)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }
}
```

> `UIImpactFeedbackGenerator` requires UIKit. Add `import UIKit` at the top of this file — it is the only UIKit import in the project.

- [ ] **Step 2: Add `import UIKit` at the top of `HomeViewModel.swift`**

The file's final top two lines should be:
```swift
import SwiftUI
import UIKit
```

- [ ] **Step 3: Add `HomeViewModel.swift` to the Xcode target, then build (⌘B)**

Expected: Clean build, no errors.

- [ ] **Step 4: Commit**

```bash
git add HomeViewModel.swift
git commit -m "feat: add HomeViewModel with phase item computation and streak passthrough"
```

---

## Task 7: HomeView

**Files:**
- Create: `HomeView.swift`

- [ ] **Step 1: Create `HomeView.swift`**

```swift
import SwiftUI

// MARK: - Color token

private extension Color {
    static let appBackground = Color(red: 0x0F / 255.0, green: 0x0E / 255.0, blue: 0x0C / 255.0)
}

// MARK: - HomeView

struct HomeView: View {
    @StateObject private var vm = HomeViewModel()

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    dateHeader
                    streakCard
                    phaseTimeline
                    Spacer(minLength: 8)
                    sosButton
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $vm.showSOS) {
            SOSView(vm: SOSViewModel())
        }
    }

    // MARK: - Subviews

    private var dateHeader: some View {
        Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
            .font(.subheadline)
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var streakCard: some View {
        VStack(spacing: 4) {
            Text("\(vm.streak)")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .accessibilityLabel("\(vm.streak) nights clean")
            Text("nights clean")
                .font(.subheadline)
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var phaseTimeline: some View {
        VStack(spacing: 0) {
            ForEach(vm.phaseItems) { item in
                PhaseRowView(item: item) {
                    guard item.status != .done else { return }
                    vm.confirmPhase(item.phase)
                }
                if item.phase != .inBed {
                    Divider().background(.white.opacity(0.08))
                }
            }
        }
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var sosButton: some View {
        Button {
            vm.showSOS = true
        } label: {
            Text("I'm about to snack")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.red.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .accessibilityLabel("SOS — I'm about to snack")
    }

    private var footer: some View {
        Text("Reddit + YouTube lock at 10:00 PM · bed by 11:00 PM")
            .font(.caption2)
            .foregroundStyle(.gray.opacity(0.6))
            .multilineTextAlignment(.center)
    }
}

// MARK: - PhaseRowView

private struct PhaseRowView: View {
    let item: PhaseItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: item.icon)
                    .font(.system(size: 18))
                    .foregroundStyle(iconColor)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.body)
                        .foregroundStyle(item.status == .pending ? .gray : .white)
                    Text(item.time)
                        .font(.caption)
                        .foregroundStyle(.gray)
                }

                Spacer()

                if item.status == .done {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .disabled(item.status == .done)
        .accessibilityLabel("\(item.name), \(item.time), \(accessibilityStatus)")
    }

    private var iconColor: Color {
        switch item.status {
        case .done:    return .green
        case .active:  return .white
        case .pending: return .gray
        }
    }

    private var accessibilityStatus: String {
        switch item.status {
        case .done:    return "completed"
        case .active:  return "up next"
        case .pending: return "pending"
        }
    }
}

// MARK: - Preview

#Preview {
    HomeView()
}
```

- [ ] **Step 2: Add `HomeView.swift` to the Xcode target**

`SOSView` is referenced but not yet created — the build will fail with an "unresolved identifier 'SOSView'" error. That is expected; it resolves in Task 9.

- [ ] **Step 3: Commit**

```bash
git add HomeView.swift
git commit -m "feat: add HomeView with streak card, phase timeline, and SOS button"
```

---

## Task 8: SOSViewModel

**Files:**
- Create: `SOSViewModel.swift`

- [ ] **Step 1: Create `SOSViewModel.swift`**

```swift
import Foundation

// MARK: - SOSStep

enum SOSStep {
    case trigger
    case intervention
    case timedOut
    case won
}

// MARK: - SOSViewModel

@MainActor
final class SOSViewModel: ObservableObject {
    @Published var step: SOSStep = .trigger
    @Published var selectedTrigger: String? = nil
    @Published var claudeMessage: String = ""
    @Published var isLoadingMessage: Bool = false
    @Published var puzzles: [Puzzle] = PuzzleBank.all.shuffled()
    @Published var puzzleIndex: Int = 0
    @Published var puzzleAnswered: Bool = false
    @Published var selectedAnswer: Int? = nil
    @Published var secondsRemaining: Int = 180

    private var timerTask: Task<Void, Never>?
    private let store: StreakStore

    init(store: StreakStore = .shared) {
        self.store = store
    }

    deinit {
        timerTask?.cancel()
    }

    // MARK: - Computed

    var currentPuzzle: Puzzle { puzzles[puzzleIndex] }

    /// Phase label derived from current time — used in the Claude prompt.
    var phaseLabel: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 21:   return "kitchen cleanup"
        case 22:   return "piano"
        case 23:   return "wind-down"
        default:   return "wind-down"
        }
    }

    // MARK: - Actions

    func startIntervention() {
        guard let trigger = selectedTrigger else { return }
        step = .intervention
        isLoadingMessage = true

        Task {
            do {
                let message = try await ClaudeService.shared.fetchSOSMessage(
                    streak: store.streak,
                    trigger: trigger,
                    phase: phaseLabel
                )
                claudeMessage = message
            } catch {
                claudeMessage = "You've made it this far — \(store.streak) clean nights. This feeling will pass in minutes. Stay strong."
            }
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

    func selectAnswer(_ index: Int) {
        guard !puzzleAnswered else { return }
        selectedAnswer = index
        puzzleAnswered = true
    }

    func nextPuzzle() {
        puzzleIndex = (puzzleIndex + 1) % puzzles.count
        puzzleAnswered = false
        selectedAnswer = nil
    }

    func markSurvived() {
        timerTask?.cancel()
        store.closeOutNight()
        step = .won
    }

    func markSlip() {
        timerTask?.cancel()
        store.markSlip()
        // Caller (SOSView) calls dismiss() after this
    }
}
```

- [ ] **Step 2: Add `SOSViewModel.swift` to the Xcode target, then build (⌘B)**

Expected: Build still fails on `SOSView` (unresolved) — that is fine. `SOSViewModel` itself should have no errors.

- [ ] **Step 3: Commit**

```bash
git add SOSViewModel.swift
git commit -m "feat: add SOSViewModel with SOSStep enum, 3-min timer, and Claude fetch"
```

---

## Task 9: SOSView

**Files:**
- Create: `SOSView.swift`

- [ ] **Step 1: Create `SOSView.swift`**

```swift
import SwiftUI

private extension Color {
    static let appBackground = Color(red: 0x0F / 255.0, green: 0x0E / 255.0, blue: 0x0C / 255.0)
}

struct SOSView: View {
    @ObservedObject var vm: SOSViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            switch vm.step {
            case .trigger:      triggerStep
            case .intervention: interventionStep
            case .timedOut:     timedOutStep
            case .won:          wonStep
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Step 1: Trigger picker

    private var triggerStep: some View {
        VStack(spacing: 24) {
            Text("What's pulling you to the kitchen?")
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.top, 48)
                .padding(.horizontal, 24)

            VStack(spacing: 12) {
                ForEach(["Boredom", "Stress", "Habit", "Still Hungry"], id: \.self) { trigger in
                    Button {
                        vm.selectedTrigger = trigger
                    } label: {
                        HStack {
                            Text(trigger)
                                .font(.body)
                                .foregroundStyle(.white)
                            Spacer()
                            if vm.selectedTrigger == trigger {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 20)
                        .background(vm.selectedTrigger == trigger ? Color.white.opacity(0.15) : Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel("Trigger: \(trigger)\(vm.selectedTrigger == trigger ? ", selected" : "")")
                }
            }
            .padding(.horizontal, 20)

            Spacer()

            Button {
                vm.startIntervention()
            } label: {
                Text("Start")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(vm.selectedTrigger == nil ? Color.gray.opacity(0.3) : Color.white.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .disabled(vm.selectedTrigger == nil)
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
            .accessibilityLabel("Start intervention")
        }
    }

    // MARK: - Step 2: Intervention

    private var interventionStep: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Timer bar
                timerBar
                    .padding(.top, 16)

                // Claude message card
                messageCard

                // Puzzle card
                puzzleCard

                // Survived button
                Button {
                    vm.markSurvived()
                } label: {
                    Text("I didn't snack")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.green.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.bottom, 40)
                .accessibilityLabel("I didn't snack — mark as survived")
            }
            .padding(.horizontal, 20)
        }
    }

    private var timerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Hold on for")
                    .font(.caption)
                    .foregroundStyle(.gray)
                Spacer()
                Text(timeString(vm.secondsRemaining))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.1))
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.7))
                        .frame(width: geo.size.width * CGFloat(vm.secondsRemaining) / 180.0, height: 6)
                        .animation(.linear(duration: 1), value: vm.secondsRemaining)
                }
            }
            .frame(height: 6)
        }
        .accessibilityLabel("Timer: \(timeString(vm.secondsRemaining)) remaining")
    }

    private var messageCard: some View {
        Group {
            if vm.isLoadingMessage {
                HStack {
                    ProgressView()
                        .tint(.white)
                    Text("Getting your message…")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                Text(vm.claudeMessage)
                    .font(.body)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private var puzzleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(vm.currentPuzzle.question)
                .font(.subheadline.bold())
                .foregroundStyle(.white)

            ForEach(vm.currentPuzzle.options.indices, id: \.self) { i in
                Button {
                    vm.selectAnswer(i)
                } label: {
                    HStack {
                        Text(vm.currentPuzzle.options[i])
                            .font(.subheadline)
                            .foregroundStyle(.white)
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(answerBackground(for: i))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .disabled(vm.puzzleAnswered)
                .accessibilityLabel("Option: \(vm.currentPuzzle.options[i])")
            }

            if vm.puzzleAnswered {
                Text(vm.currentPuzzle.explanation)
                    .font(.caption)
                    .foregroundStyle(.gray)

                Button("Next puzzle →") {
                    vm.nextPuzzle()
                }
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.7))
                .accessibilityLabel("Next puzzle")
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func answerBackground(for index: Int) -> Color {
        guard vm.puzzleAnswered else { return .white.opacity(0.08) }
        if index == vm.currentPuzzle.correctIndex { return .green.opacity(0.3) }
        if index == vm.selectedAnswer             { return .red.opacity(0.3)   }
        return .white.opacity(0.04)
    }

    // MARK: - Step 3: Timed out

    private var timedOutStep: some View {
        VStack(spacing: 32) {
            Spacer()

            Text("Time's up — did you make it?")
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(spacing: 12) {
                Button {
                    vm.markSurvived()
                } label: {
                    Text("I didn't snack")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.green.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("I didn't snack")

                Button {
                    vm.markSlip()
                    dismiss()
                } label: {
                    Text("I slipped")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("I slipped — reset streak")
            }
            .padding(.horizontal, 20)

            Spacer()
        }
    }

    // MARK: - Step 4: Won

    private var wonStep: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text("\(StreakStore.shared.streak)")
                .font(.system(size: 80, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .accessibilityLabel("\(StreakStore.shared.streak) nights clean")

            Text("Clean nights. You chose yourself tonight.")
                .font(.headline)
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
            .accessibilityLabel("Done — close intervention")
        }
    }

    // MARK: - Helpers

    private func timeString(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Preview

#Preview {
    SOSView(vm: SOSViewModel())
}
```

- [ ] **Step 2: Add `SOSView.swift` to the Xcode target, then build (⌘B)**

Expected: Clean build, no errors. `SOSView` is now defined, resolving the reference in `HomeView`.

- [ ] **Step 3: Commit**

```bash
git add SOSView.swift
git commit -m "feat: add SOSView with trigger picker, intervention, timeout prompt, and win screen"
```

---

## Task 10: App Entry Point

**Files:**
- Create: `EveningWatchApp.swift`

- [ ] **Step 1: Replace the default `EveningWatchApp.swift` Xcode generated (or create it)**

The default Xcode-generated file typically has a `ContentView()` reference. Replace the entire file with:

```swift
import SwiftUI
import UserNotifications

@main
struct EveningWatchApp: App {
    init() {
        StreakStore.shared.resetPhasesIfNewDay()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .task {
                    let granted = (try? await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                    if granted {
                        NotificationManager.shared.scheduleNightly()
                    }
                }
        }
    }
}
```

- [ ] **Step 2: Add `EveningWatchApp.swift` to the Xcode target (or confirm it's already there from project creation)**

- [ ] **Step 3: Build and run on simulator (⌘R)**

Expected:
- App launches to `HomeView` with dark background
- iOS system notification permission dialog appears
- Console shows no errors

- [ ] **Step 4: Commit**

```bash
git add EveningWatchApp.swift
git commit -m "feat: add app entry point with notification auth and phase reset on launch"
```

---

## Task 11: Xcode Manual Steps

This task is a checklist of everything to do in Xcode — no code changes.

- [ ] **Step 1: Add all new files to the EveningWatch target**

In Xcode, for each file listed below, select it in the Project Navigator and check the box next to your target in the File Inspector (right panel):
- `StreakStore.swift`
- `NotificationManager.swift`
- `ClaudeService.swift`
- `PuzzleBank.swift`
- `HomeViewModel.swift`
- `HomeView.swift`
- `SOSViewModel.swift`
- `SOSView.swift`
- `EveningWatchApp.swift`
- `Secrets.swift` (the real one you created in Task 1 Step 3)

Do **not** add `Secrets.swift.template` to the target.

- [ ] **Step 2: Verify App Transport Security allows the Anthropic API**

Open `Info.plist`. Confirm there is no `NSAppTransportSecurity` key that would block `https://api.anthropic.com`. HTTPS is allowed by default on iOS — no change needed unless you see a key that restricts it.

- [ ] **Step 3: Confirm the deployment target is iOS 17+**

In the project settings, under General → Minimum Deployments, set iOS to **17.0**.

- [ ] **Step 4: Delete the auto-generated `ContentView.swift`**

Xcode generates `ContentView.swift` by default. It is no longer used — delete it (Move to Trash).

- [ ] **Step 5: Final build and smoke test (⌘R on a real device or simulator)**

Verify:
1. App opens to the dark `HomeView`
2. Streak shows `0` on first run
3. Tapping a phase row marks it done (checkmark appears, haptic fires)
4. Tapping "I'm about to snack" presents `SOSView` full-screen
5. Selecting a trigger enables the Start button
6. Tapping Start shows the intervention screen with the timer counting down
7. Answering a puzzle shows correct/incorrect feedback and a "Next puzzle" link
8. Tapping "I didn't snack" on the intervention screen advances to the win screen
9. Streak on the win screen reflects the new count

- [ ] **Step 6: Final commit**

```bash
git add -A
git commit -m "chore: final Xcode configuration and project cleanup"
```
