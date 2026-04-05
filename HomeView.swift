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
                    guard item.status != .pending else { return }
                    vm.confirmPhase(item.phase)
                }
                if item.phase != Phase.allCases.last {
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
            Text("I'm thinking of eating")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.red.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .accessibilityLabel("SOS — I'm thinking of eating")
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
        .disabled(item.status == .pending)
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
