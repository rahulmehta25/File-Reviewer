import SwiftUI
import AppKit

struct ReviewView: View {
    @ObservedObject var viewModel: FileReviewViewModel
    @StateObject private var annotationState = AnnotationState()
    @State private var showShortcuts = false
    @State private var eventMonitor: Any?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: {
                    if annotationState.isAnnotating {
                        annotationState.reset()
                    } else {
                        viewModel.mode = nil
                    }
                }) {
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.white.opacity(0.7))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 8)

                if let mode = viewModel.mode {
                    Image(systemName: mode.icon)
                        .foregroundColor(.white.opacity(0.7))
                    Text(mode.rawValue)
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.7))
                }

                Spacer()

                if viewModel.isInGroup, case .group(let group) = viewModel.currentItem {
                    HStack(spacing: 4) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.caption)
                        Text("\((viewModel.currentGroupFileIndex ?? 0) + 1)/\(group.count)")
                            .font(.caption.bold())
                    }
                    .foregroundColor(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.blue.opacity(0.2)))
                }

                Text("\(viewModel.currentItemIndex + 1) / \(viewModel.reviewItems.count)")
                    .font(.headline)
                    .foregroundColor(.white)

                Spacer()

                if viewModel.isStarred {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                        .font(.caption)
                }

                Text("\(viewModel.remaining) remaining")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding()
            .background(Color.black.opacity(0.3))

            // Preview area
            if let url = viewModel.currentFile {
                ZStack(alignment: .topLeading) {
                    FilePreviewView(url: url)
                        .id(url)
                        .onTapGesture(count: 2) {
                            let ext = url.pathExtension.lowercased()
                            if ["png", "jpg", "jpeg", "gif", "webp", "heic"].contains(ext) {
                                annotationState.isAnnotating = true
                            }
                        }

                    if annotationState.isAnnotating {
                        AnnotationOverlayView(state: annotationState, imageURL: url)
                    }

                    // Category badge
                    if let categorized = viewModel.categorizedFiles[url],
                       categorized.category != .unknown {
                        CategoryBadgeView(
                            category: categorized.category,
                            confidence: categorized.confidence
                        )
                        .padding(12)
                        .transition(.opacity.combined(with: .scale))
                        .animation(.easeInOut(duration: 0.3), value: viewModel.categorizedFiles[url]?.category)
                    }

                    // Group stack indicator
                    if !viewModel.isInGroup,
                       case .group(let group) = viewModel.currentItem {
                        GroupStackView(group: group)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .topTrailing)
                            .onTapGesture {
                                viewModel.expandGroup()
                            }
                    }
                }
            }

            // File info
            if let url = viewModel.currentFile {
                FileInfoBar(url: url)
            }

            // Bottom bar
            if annotationState.isAnnotating {
                if let url = viewModel.currentFile {
                    AnnotationToolbar(state: annotationState, imageURL: url) {
                        annotationState.reset()
                    }
                }
            } else {
                // Action buttons
                HStack(spacing: 40) {
                    ActionButton(
                        icon: "trash.fill",
                        label: "Delete",
                        shortcut: "D",
                        color: .red,
                        action: viewModel.deleteCurrent
                    )

                    ActionButton(
                        icon: "checkmark.circle.fill",
                        label: "Keep",
                        shortcut: "K",
                        color: .green,
                        action: viewModel.keepCurrent
                    )

                    ActionButton(
                        icon: viewModel.isStarred ? "star.fill" : "star",
                        label: viewModel.isStarred ? "Unstar" : "Star",
                        shortcut: "S",
                        color: .yellow,
                        action: viewModel.toggleStar
                    )

                    ActionButton(
                        icon: "arrow.up.forward.square",
                        label: "Open",
                        shortcut: "⏎",
                        color: .blue,
                        action: viewModel.openInDefaultApp
                    )
                }
                .padding(.vertical, 24)
                .background(Color.black.opacity(0.3))
            }
        }
        .overlay {
            if showShortcuts {
                ShortcutOverlayView(isPresented: $showShortcuts)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: showShortcuts)
        .onAppear { installKeyHandler() }
        .onDisappear { removeKeyHandler() }
    }

    private func installKeyHandler() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Don't capture when modifier keys are pressed (allow Cmd+C etc.)
            if event.modifierFlags.contains(.command) { return event }

            // Don't capture keyboard in annotation mode (except Escape)
            if annotationState.isAnnotating {
                if event.keyCode == 53 { // Escape
                    annotationState.reset()
                    return nil
                }
                return event
            }

            guard let chars = event.charactersIgnoringModifiers else { return event }

            switch chars {
            case "d":
                viewModel.deleteCurrent()
                return nil
            case "k":
                viewModel.keepCurrent()
                return nil
            case "s":
                viewModel.toggleStar()
                return nil
            case " ":
                viewModel.quickLookCurrent()
                return nil
            case "?":
                showShortcuts.toggle()
                return nil
            case "\r":
                viewModel.openInDefaultApp()
                return nil
            default:
                break
            }

            // Backspace/Delete key
            if event.keyCode == 51 {
                viewModel.deleteCurrent()
                return nil
            }

            // Left arrow = previous, Right arrow = next
            if event.keyCode == 123 {
                viewModel.goToPrevious()
                return nil
            }
            if event.keyCode == 124 {
                viewModel.goToNext()
                return nil
            }

            // Escape to dismiss shortcuts or go back
            if event.keyCode == 53 {
                if showShortcuts {
                    showShortcuts = false
                    return nil
                }
            }

            return event
        }
    }

    private func removeKeyHandler() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
