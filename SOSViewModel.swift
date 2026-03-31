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
