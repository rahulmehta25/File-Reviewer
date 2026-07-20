import SwiftUI

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.white)
            Text("Finding files...")
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

struct EmptyStateView: View {
    let mode: ReviewMode
    let onRefresh: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "tray")
                .font(.system(size: 64))
                .foregroundColor(.white.opacity(0.3))

            Text("No \(mode.rawValue.lowercased()) found")
                .font(.title2)
                .foregroundColor(.white.opacity(0.7))

            HStack(spacing: 16) {
                Button("Back") { onBack() }
                    .buttonStyle(.bordered)

                Button("Refresh") { onRefresh() }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.top)
        }
    }
}

struct CompletedView: View {
    let kept: Int
    let deleted: Int
    let starred: Int
    let onStartOver: () -> Void
    var onResetHistory: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "sparkles")
                .font(.system(size: 64))
                .foregroundStyle(.linearGradient(
                    colors: [.green, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            Text("All done!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(.white)

            HStack(spacing: 40) {
                StatBox(value: kept, label: "Kept", color: .green)
                StatBox(value: deleted, label: "Deleted", color: .red)
                if starred > 0 {
                    StatBox(value: starred, label: "Starred", color: .yellow)
                }
            }

            VStack(spacing: 12) {
                Button("Review More") {
                    onStartOver()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                if let reset = onResetHistory {
                    Button("Review All Again") {
                        reset()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .foregroundColor(.white.opacity(0.6))
                }
            }
            .padding(.top)
        }
    }
}

struct StatBox: View {
    let value: Int
    let label: String
    let color: Color

    var body: some View {
        VStack {
            Text("\(value)")
                .font(.system(size: 48, weight: .bold))
                .foregroundColor(color)
            Text(label)
                .foregroundColor(.white.opacity(0.7))
        }
    }
}
