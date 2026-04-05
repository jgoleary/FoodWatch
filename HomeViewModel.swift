import Combine
import SwiftUI
import UIKit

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
    private var cancellables = Set<AnyCancellable>()

    init() {
        self.store = StreakStore.shared
        StreakStore.shared.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    var streak: Int { store.streak }
    var phases: PhaseFlags { store.phaseFlags }

    /// The first incomplete phase — what the user should do next.
    var currentPhase: Phase {
        let f = store.phaseFlags
        if !f.dinnerDone    { return .dinnerDone    }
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
            PhaseItem(phase: .dinnerDone,    icon: "fork.knife.circle",    name: "Dinner Done",    time: "by 8:00 PM",
                      status: status(for: .dinnerDone,    isDone: f.dinnerDone)),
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
        let flags = store.phaseFlags
        let isDone: Bool
        switch phase {
        case .dinnerDone:    isDone = flags.dinnerDone
        case .kitchenClosed: isDone = flags.kitchenClosed
        case .teethBrushed:  isDone = flags.teethBrushed
        case .laptopLocked:  isDone = flags.laptopLocked
        case .atPiano:       isDone = flags.atPiano
        case .inBed:         isDone = flags.inBed
        }
        if isDone {
            store.unmarkPhaseComplete(phase)
        } else {
            store.markPhaseComplete(phase)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}
