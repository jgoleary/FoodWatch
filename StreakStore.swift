import Foundation

// MARK: - Phase enum

enum Phase: String, CaseIterable, Codable {
    case dinnerDone
    case kitchenClosed
    case teethBrushed
    case laptopLocked
    case atPiano
    case inBed
}

// MARK: - PhaseFlags

struct PhaseFlags: Codable, Equatable {
    var dinnerDone: Bool = false
    var kitchenClosed: Bool = false
    var teethBrushed: Bool = false
    var laptopLocked: Bool = false
    var atPiano: Bool = false
    var inBed: Bool = false
    var slipLogged: Bool = false
}

// MARK: - StreakStore

@MainActor
final class StreakStore: ObservableObject {
    static let shared = StreakStore()

    let defaults: UserDefaults

    enum Keys {
        static let streak = "streak"
        static let lastCleanDate = "lastCleanDate"
        static let phaseFlags = "phaseFlags"
        static let phaseDate = "phaseDate"
        static let foodLog = "foodLog"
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

    @Published private(set) var foodLog: [FoodEntry] {
        didSet {
            if let data = try? JSONEncoder().encode(foodLog) {
                defaults.set(data, forKey: Keys.foodLog)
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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        streak = defaults.integer(forKey: Keys.streak)
        if let data = defaults.data(forKey: Keys.phaseFlags),
           let flags = try? JSONDecoder().decode(PhaseFlags.self, from: data) {
            phaseFlags = flags
        } else {
            phaseFlags = PhaseFlags()
        }
        if let data = defaults.data(forKey: Keys.foodLog),
           let log = try? JSONDecoder().decode([FoodEntry].self, from: data) {
            foodLog = log
        } else {
            foodLog = []
        }
    }

    // MARK: - Public API

    func markPhaseComplete(_ phase: Phase) {
        switch phase {
        case .dinnerDone:     phaseFlags.dinnerDone = true
        case .kitchenClosed:  phaseFlags.kitchenClosed = true
        case .teethBrushed:   phaseFlags.teethBrushed = true
        case .laptopLocked:   phaseFlags.laptopLocked = true
        case .atPiano:
            phaseFlags.atPiano = true
            NotificationManager.shared.cancelPianoFollowUp()
        case .inBed:          phaseFlags.inBed = true
        }
    }

    func unmarkPhaseComplete(_ phase: Phase) {
        switch phase {
        case .dinnerDone:    phaseFlags.dinnerDone    = false
        case .kitchenClosed: phaseFlags.kitchenClosed = false
        case .teethBrushed:  phaseFlags.teethBrushed  = false
        case .laptopLocked:  phaseFlags.laptopLocked  = false
        case .atPiano:       phaseFlags.atPiano        = false
        case .inBed:         phaseFlags.inBed          = false
        }
    }

    func appendFoodLog(_ food: String) {
        foodLog.append(FoodEntry(food: food, time: Date()))
    }

    func markSlip() {
        guard phaseFlags.dinnerDone else { return }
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
        foodLog = []
        phaseDate = Date()
    }

    /// Call on every app launch. Resets phase flags if it is a new calendar day.
    func resetPhasesIfNewDay() {
        if let date = phaseDate, Calendar.current.isDateInToday(date) { return }
        phaseFlags = PhaseFlags()
        foodLog = []
        phaseDate = Date()
    }
}
