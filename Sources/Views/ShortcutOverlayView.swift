import SwiftUI

struct ShortcutOverlayView: View {
    @Binding var isPresented: Bool

    private let shortcuts: [(key: String, description: String)] = [
        ("J", "Next file"),
        ("K", "Previous file"),
        ("D", "Delete file"),
        ("S", "Star / Unstar"),
        ("Space", "Quick Look preview"),
        ("Return", "Open in default app"),
        ("Double-click", "Annotate image"),
        ("?", "Toggle this overlay"),
        ("Esc", "Dismiss / Go back"),
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture { isPresented = false }

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Keyboard Shortcuts")
                        .font(.title2.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: { isPresented = false }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }

                Divider().background(Color.white.opacity(0.3))

                ForEach(shortcuts, id: \.key) { shortcut in
                    HStack(spacing: 16) {
                        Text(shortcut.key)
                            .font(.system(.body, design: .monospaced).bold())
                            .frame(width: 80, alignment: .center)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.white.opacity(0.15))
                            )

                        Text(shortcut.description)
                            .foregroundColor(.white.opacity(0.8))

                        Spacer()
                    }
                }
            }
            .padding(28)
            .frame(width: 380)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(hex: "1a1a2e").opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.5), radius: 30)
        }
    }
}
