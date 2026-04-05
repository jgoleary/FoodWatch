import Combine
import Foundation

// MARK: - SOSStep

enum SOSStep {
    case hungerCheck
    case trigger
    case foodEntry
    case foodGuidance
    case intervention
    case timedOut
    case won
}

// MARK: - SOSViewModel

@MainActor
final class SOSViewModel: ObservableObject {
    @Published var step: SOSStep = .hungerCheck
    @Published var selectedTrigger: String? = nil
    @Published var claudeMessage: String = ""
    @Published var isLoadingMessage: Bool = false
    @Published var puzzles: [Puzzle] = PuzzleBank.all.shuffled()
    @Published var puzzleIndex: Int = 0
    @Published var puzzleAnswered: Bool = false
    @Published var selectedAnswer: Int? = nil
    @Published var secondsRemaining: Int = 180
    @Published var correctAnswers: Int = 0
    @Published var totalAnswered: Int = 0
    @Published var foodInput: String = ""
    @Published var foodGuidanceMessage: String = ""
    @Published var isLoadingFoodGuidance: Bool = false

    private var timerTask: Task<Void, Never>?
    private var foodGuidanceTask: Task<Void, Never>?
    private let store: StreakStore
    private var cancellables = Set<AnyCancellable>()

    init() {
        self.store = StreakStore.shared
        StreakStore.shared.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    deinit {
        timerTask?.cancel()
        foodGuidanceTask?.cancel()
    }

    // MARK: - Computed

    var currentPuzzle: Puzzle { puzzles[puzzleIndex] }
    var streak: Int { store.streak }
    var scorePercent: Int {
        guard totalAnswered > 0 else { return 0 }
        return Int(round(Double(correctAnswers) / Double(totalAnswered) * 100))
    }

    /// Phase label derived from current phase progress — used in the Claude prompt.
    var phaseLabel: String {
        let f = store.phaseFlags
        if !f.dinnerDone    { return "dinnertime"      }
        if !f.kitchenClosed { return "kitchen cleanup" }
        if !f.teethBrushed  { return "brushing teeth"  }
        if !f.laptopLocked  { return "couch time"      }
        if !f.atPiano       { return "piano"            }
        return "wind-down"
    }

    // MARK: - Actions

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

        foodGuidanceTask = Task {
            defer { isLoadingFoodGuidance = false }
            guard !Task.isCancelled else { return }
            let result = try? await ClaudeService.shared.fetchFoodGuidance(
                food: trimmed,
                log: priorLog
            )
            guard !Task.isCancelled else { return }
            foodGuidanceMessage = result ?? "Take a breath before you reach for that. Will you feel good about this in the morning?"
        }
    }

    // Synthetic trigger used when the user changes their mind after seeing food guidance.
    private static let stillHungryTrigger = "Still Hungry"

    func changedMind() {
        foodGuidanceTask?.cancel()
        selectedTrigger = SOSViewModel.stillHungryTrigger
        foodInput = ""
        foodGuidanceMessage = ""
        startIntervention()
    }

    func acceptFood() {
        step = .hungerCheck
        foodInput = ""
        foodGuidanceMessage = ""
    }

    func startIntervention() {
        guard let trigger = selectedTrigger else { return }
        step = .intervention
        isLoadingMessage = true

        Task {
            async let messageResult = ClaudeService.shared.fetchSOSMessage(
                streak: store.streak,
                trigger: trigger,
                phase: phaseLabel
            )
            async let puzzleResult = ClaudeService.shared.fetchPuzzles()

            let message = try? await messageResult
            let generated = try? await puzzleResult

            claudeMessage = message ?? "You've made it this far — \(store.streak) clean nights. This feeling will pass in minutes. Stay strong."
            puzzles = (generated?.isEmpty == false ? generated! : PuzzleBank.all).shuffled()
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
        totalAnswered += 1
        if index == currentPuzzle.correctIndex { correctAnswers += 1 }
    }

    func nextPuzzle() {
        puzzleIndex = (puzzleIndex + 1) % puzzles.count
        puzzleAnswered = false
        selectedAnswer = nil
    }

    func markSurvived() {
        timerTask?.cancel()
        step = .won
    }

    func markSlip() {
        timerTask?.cancel()
        store.markSlip()
        // Caller (SOSView) calls dismiss() after this
    }
}
