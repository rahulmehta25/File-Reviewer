import SwiftUI

struct GroupStackView: View {
    let group: FileGroup

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "square.stack.3d.up")
                .font(.caption)
            Text("\(group.count)")
                .font(.caption.bold())
            Text(group.label)
                .font(.caption2)
                .lineLimit(1)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Color.blue.opacity(0.6))
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
        )
    }
}
