import Testing
@testable import EveningWatch

@MainActor
struct SOSViewModelTests {

    // MARK: - selectAnswer

    @Test func selectCorrectAnswerIncrementsCorrectAnswers() {
        let vm = SOSViewModel()
        let correct = vm.currentPuzzle.correctIndex
        vm.selectAnswer(correct)
        #expect(vm.totalAnswered == 1)
        #expect(vm.correctAnswers == 1)
    }

    @Test func selectWrongAnswerDoesNotIncrementCorrectAnswers() {
        let vm = SOSViewModel()
        let wrong = (vm.currentPuzzle.correctIndex + 1) % vm.currentPuzzle.options.count
        vm.selectAnswer(wrong)
        #expect(vm.totalAnswered == 1)
        #expect(vm.correctAnswers == 0)
    }

    @Test func selectAnswerIsIdempotentAfterFirstTap() {
        let vm = SOSViewModel()
        vm.selectAnswer(0)
        vm.selectAnswer(0)
        #expect(vm.totalAnswered == 1)
    }

    // MARK: - scorePercent

    @Test func scorePercent_zeroWhenNoAnswers() {
        let vm = SOSViewModel()
        #expect(vm.scorePercent == 0)
    }

    @Test func scorePercent_100WhenAllCorrect() {
        let vm = SOSViewModel()
        // Answer 3 puzzles correctly in a row
        for _ in 0..<3 {
            vm.selectAnswer(vm.currentPuzzle.correctIndex)
            vm.nextPuzzle()
        }
        #expect(vm.scorePercent == 100)
    }

    @Test func scorePercent_50WhenHalfCorrect() {
        let vm = SOSViewModel()
        // Directly set counters — scorePercent is a pure computed property
        vm.correctAnswers = 1
        vm.totalAnswered  = 2
        #expect(vm.scorePercent == 50)
    }

    @Test func scorePercent_roundsDown() {
        let vm = SOSViewModel()
        // 1/3 = 33.33... → rounds to 33
        vm.correctAnswers = 1
        vm.totalAnswered  = 3
        #expect(vm.scorePercent == 33)
    }

    @Test func scorePercent_roundsUp() {
        let vm = SOSViewModel()
        // 2/3 = 66.67... → rounds to 67
        vm.correctAnswers = 2
        vm.totalAnswered  = 3
        #expect(vm.scorePercent == 67)
    }

    // MARK: - nextPuzzle

    @Test func nextPuzzleAdvancesIndex() {
        let vm = SOSViewModel()
        let before = vm.puzzleIndex
        vm.nextPuzzle()
        #expect(vm.puzzleIndex == (before + 1) % vm.puzzles.count)
    }

    @Test func nextPuzzleWrapsAtEnd() {
        let vm = SOSViewModel()
        vm.puzzleIndex = vm.puzzles.count - 1
        vm.nextPuzzle()
        #expect(vm.puzzleIndex == 0)
    }

    @Test func nextPuzzleResetsAnsweredState() {
        let vm = SOSViewModel()
        vm.selectAnswer(0)
        #expect(vm.puzzleAnswered == true)
        vm.nextPuzzle()
        #expect(vm.puzzleAnswered == false)
        #expect(vm.selectedAnswer == nil)
    }
}
