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
            case .hungerCheck:  hungerCheckStep
            case .trigger:      triggerStep
            case .foodEntry:    foodEntryStep
            case .foodGuidance: foodGuidanceStep
            case .intervention: interventionStep
            case .timedOut:     timedOutStep
            case .won:          wonStep
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Step 0: Hunger check

    private var hungerCheckStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("Are you hungry right now?")
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(spacing: 12) {
                Button {
                    vm.answerHungry(true)
                } label: {
                    Text("Yes, I'm hungry")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("Yes, I'm hungry — continue to food entry")

                Button {
                    vm.answerHungry(false)
                } label: {
                    Text("No, not really")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("No, not really — skip to trigger screen")
            }
            .padding(.horizontal, 20)

            Spacer()
        }
    }

    // MARK: - Step 1b: Food entry (hungry path)

    private var foodEntryStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("What are you going to eat?")
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            TextField("e.g. a bowl of cereal", text: $vm.foodInput)
                .font(.body)
                .foregroundStyle(.white)
                .tint(.white)
                .submitLabel(.done)
                .onSubmit { vm.submitFood() }
                .padding(16)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 20)

            Button {
                vm.submitFood()
            } label: {
                Text("Get guidance")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        vm.foodInput.trimmingCharacters(in: .whitespaces).isEmpty
                            ? Color.gray.opacity(0.3)
                            : Color.white.opacity(0.15)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .disabled(vm.foodInput.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel("Get guidance on what you're about to eat")
            .accessibilityHint("Enter a food first")
            .padding(.horizontal, 20)

            Spacer()
        }
    }

    // MARK: - Step 1c: Food guidance (hungry path)

    private var foodGuidanceStep: some View {
        VStack(spacing: 32) {
            Spacer()

            if vm.isLoadingFoodGuidance {
                HStack {
                    ProgressView()
                        .tint(.white)
                    Text("Thinking…")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)
            } else {
                Text(vm.foodGuidanceMessage)
                    .font(.body)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 20)
            }

            if !vm.isLoadingFoodGuidance {
                VStack(spacing: 12) {
                    Button {
                        vm.changedMind()
                    } label: {
                        Text("Help me reconsider.")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .accessibilityLabel("Help me reconsider — start distraction")

                    Button {
                        vm.acceptFood()
                        dismiss()
                    } label: {
                        Text("Yeah, this is what I want.")
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .accessibilityLabel("Yeah, this is what I want — go back to home screen")
                }
                .padding(.horizontal, 20)
            }

            Spacer()
        }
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

                // Puzzle card and survived button appear once both fetches complete
                if !vm.isLoadingMessage {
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
            HStack {
                Text(vm.currentPuzzle.question)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Spacer()
                if vm.totalAnswered > 0 {
                    Text("\(vm.scorePercent)%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(vm.scorePercent >= 70 ? .green : .orange)
                        .accessibilityLabel("\(vm.scorePercent) percent correct")
                }
            }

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

            Text("\(vm.streak)")
                .font(.system(size: 80, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .accessibilityLabel("\(vm.streak) nights clean")

            Text("Clean nights. You chose yourself tonight.")
                .font(.headline)
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            if vm.totalAnswered > 0 {
                Text("Puzzle score: \(vm.correctAnswers)/\(vm.totalAnswered) (\(vm.scorePercent)%)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(vm.scorePercent >= 70 ? .green : .orange)
                    .accessibilityLabel("Puzzle score: \(vm.correctAnswers) of \(vm.totalAnswered), \(vm.scorePercent) percent")
            }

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
