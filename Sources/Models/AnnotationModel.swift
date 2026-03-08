import SwiftUI

enum AnnotationTool: String, CaseIterable {
    case arrow = "Arrow"
    case rectangle = "Rectangle"
    case blur = "Blur"
    case text = "Text"

    var icon: String {
        switch self {
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .blur: return "aqi.medium"
        case .text: return "textformat"
        }
    }
}

struct Annotation: Identifiable {
    let id = UUID()
    var tool: AnnotationTool
    var startPoint: CGPoint
    var endPoint: CGPoint
    var color: Color = .red
    var lineWidth: CGFloat = 3.0
    var text: String?
}

class AnnotationState: ObservableObject {
    @Published var annotations: [Annotation] = []
    @Published var currentTool: AnnotationTool = .arrow
    @Published var currentColor: Color = .red
    @Published var lineWidth: CGFloat = 3.0
    @Published var isAnnotating: Bool = false
    @Published var activeAnnotation: Annotation?
    @Published var isPlacingText: Bool = false
    @Published var textPosition: CGPoint = .zero

    func addAnnotation(_ annotation: Annotation) {
        annotations.append(annotation)
    }

    func undo() {
        _ = annotations.popLast()
    }

    func clear() {
        annotations.removeAll()
        activeAnnotation = nil
        isPlacingText = false
    }

    func reset() {
        clear()
        isAnnotating = false
    }
}
