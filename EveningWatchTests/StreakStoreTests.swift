import Testing
import Foundation
@testable import EveningWatch

@MainActor
struct StreakStoreTests {

    // Each test gets its own isolated UserDefaults suite — no shared state.
    private func makeStore() -> StreakStore {
        StreakStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    }

    // MARK: - markSlip

    @Test func markSlip_afterDinnerDone_resetsStreak() {
        let store = makeStore()
        store.markPhaseComplete(.dinnerDone)
        store.markPhaseComplete(.inBed)
        store.closeOutNight()          // streak becomes 1
        store.markPhaseComplete(.dinnerDone)
        store.markSlip()
        #expect(store.streak == 0)
        #expect(store.phaseFlags.slipLogged == true)
    }

    @Test func markSlip_beforeDinnerDone_doesNothing() {
        let store = makeStore()
        store.markPhaseComplete(.dinnerDone)
        store.markPhaseComplete(.inBed)
        store.closeOutNight()          // streak becomes 1
        // dinnerDone is reset by closeOutNight — slip is pre-dinner
        store.markSlip()
        #expect(store.streak == 1)
        #expect(store.phaseFlags.slipLogged == false)
    }

    // MARK: - closeOutNight

    @Test func closeOutNightIncrementsStreak() {
        let store = makeStore()
        store.markPhaseComplete(.inBed)
        store.closeOutNight()
        #expect(store.streak == 1)
        #expect(store.phaseFlags == PhaseFlags())   // all flags reset
    }

    @Test func closeOutNightNoOpWhenSlipped() {
        let store = makeStore()
        store.markPhaseComplete(.dinnerDone)
        store.markPhaseComplete(.inBed)
        store.markSlip()               // dinnerDone=true: slipLogged = true, streak = 0
        store.closeOutNight()          // guard fails: slipLogged is true
        #expect(store.streak == 0)
    }

    @Test func closeOutNightNoOpWhenNotInBed() {
        let store = makeStore()
        let before = store.streak
        store.closeOutNight()          // guard fails: inBed is false
        #expect(store.streak == before)
    }

    @Test func closeOutNightAccumulatesStreak() {
        let store = makeStore()
        for _ in 1...3 {
            store.markPhaseComplete(.inBed)
            store.closeOutNight()
        }
        #expect(store.streak == 3)
    }

    // MARK: - markPhaseComplete / unmarkPhaseComplete

    @Test func markAndUnmarkPhase() {
        let store = makeStore()
        store.markPhaseComplete(.kitchenClosed)
        #expect(store.phaseFlags.kitchenClosed == true)
        store.unmarkPhaseComplete(.kitchenClosed)
        #expect(store.phaseFlags.kitchenClosed == false)
    }

    @Test func markAllPhases() {
        let store = makeStore()
        // Note: markPhaseComplete(.atPiano) calls NotificationManager.shared.cancelPianoFollowUp().
        // In the simulator this is a no-op (no notification permissions granted in tests),
        // but be aware of this side effect if notification infrastructure changes.
        for phase in Phase.allCases {
            store.markPhaseComplete(phase)
        }
        #expect(store.phaseFlags.kitchenClosed == true)
        #expect(store.phaseFlags.teethBrushed  == true)
        #expect(store.phaseFlags.laptopLocked  == true)
        #expect(store.phaseFlags.atPiano       == true)
        #expect(store.phaseFlags.inBed         == true)
    }

    // MARK: - resetPhasesIfNewDay

    @Test func resetPhasesIfNewDay_preservesFlagsOnSameDay() {
        let store = makeStore()
        // Simulate that phases were set today by writing today's date to the
        // same defaults suite under the key the method reads.
        store.defaults.set(Date(), forKey: StreakStore.Keys.phaseDate)
        store.markPhaseComplete(.kitchenClosed)
        store.resetPhasesIfNewDay()
        #expect(store.phaseFlags.kitchenClosed == true)  // unchanged
    }

    @Test func resetPhasesIfNewDay_resetsFlagsOnNewDay() {
        let store = makeStore()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        store.defaults.set(yesterday, forKey: StreakStore.Keys.phaseDate)
        store.markPhaseComplete(.kitchenClosed)
        store.resetPhasesIfNewDay()
        #expect(store.phaseFlags.kitchenClosed == false)  // reset
    }

    // MARK: - foodLog

    @Test func appendFoodLogAddsEntry() {
        let store = makeStore()
        store.appendFoodLog("chips")
        #expect(store.foodLog.count == 1)
        #expect(store.foodLog[0].food == "chips")
    }

    @Test func appendFoodLogAccumulatesEntries() {
        let store = makeStore()
        store.appendFoodLog("chips")
        store.appendFoodLog("ice cream")
        #expect(store.foodLog.count == 2)
        #expect(store.foodLog[1].food == "ice cream")
    }

    @Test func resetPhasesIfNewDayClearsFoodLog() {
        let store = makeStore()
        store.appendFoodLog("chips")
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        store.defaults.set(yesterday, forKey: StreakStore.Keys.phaseDate)
        store.resetPhasesIfNewDay()
        #expect(store.foodLog.isEmpty)
    }

    @Test func resetPhasesIfNewDay_preservesFoodLogSameDay() {
        let store = makeStore()
        store.appendFoodLog("chips")
        store.defaults.set(Date(), forKey: StreakStore.Keys.phaseDate)
        store.resetPhasesIfNewDay()
        #expect(store.foodLog.count == 1)
    }
}
