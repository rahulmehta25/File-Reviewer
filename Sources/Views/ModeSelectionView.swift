import SwiftUI

struct ModeSelectionView: View {
    let onSelect: (ReviewMode) -> Void

    var body: some View {
        VStack(spacing: 32) {
            VStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 48))
                    .foregroundStyle(.linearGradient(
                        colors: [.purple, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))

                Text("File Reviewer")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)

                Text("Clean up your files quickly")
                    .font(.title3)
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(.bottom, 20)

            HStack(spacing: 24) {
                ForEach(ReviewMode.allCases, id: \.self) { mode in
                    ModeButton(mode: mode) {
                        onSelect(mode)
                    }
                }
            }

            Text("Press ? for keyboard shortcuts")
                .font(.caption)
                .foregroundColor(.white.opacity(0.4))
                .padding(.top, 20)
        }
    }
}

struct ModeButton: View {
    let mode: ReviewMode
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 16) {
                Image(systemName: mode.icon)
                    .font(.system(size: 40))

                Text(mode.rawValue)
                    .font(.headline)
            }
            .foregroundColor(.white)
            .frame(width: 160, height: 140)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(isHovering ? Color.white.opacity(0.2) : Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
            )
            .scaleEffect(isHovering ? 1.05 : 1.0)
            .animation(.spring(response: 0.3), value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
