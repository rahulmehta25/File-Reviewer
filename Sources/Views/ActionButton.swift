import SwiftUI

struct ActionButton: View {
    let icon: String
    let label: String
    let shortcut: String
    let color: Color
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 32))
                Text(label)
                    .font(.headline)
                Text(shortcut)
                    .font(.caption)
                    .opacity(0.6)
            }
            .foregroundColor(.white)
            .frame(width: 130, height: 110)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(color.opacity(isHovering ? 0.9 : 0.7))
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
