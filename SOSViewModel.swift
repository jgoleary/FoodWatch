import Combine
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
    @Published var correctAnswers: Int = 0
    @Published var totalAnswered: Int = 0

    private var timerTask: Task<Void, Never>?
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
        if !f.kitchenClosed { return "kitchen cleanup" }
        if !f.teethBrushed  { return "brushing teeth" }
        if !f.laptopLocked  { return "couch time" }
        if !f.atPiano       { return "piano" }
        return "wind-down"
    }

    // MARK: - Actions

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
