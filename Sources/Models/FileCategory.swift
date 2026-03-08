import SwiftUI

enum FileCategory: String, CaseIterable {
    case code = "Code"
    case uiMockup = "UI Mockup"
    case chat = "Chat"
    case document = "Document"
    case meme = "Meme"
    case photo = "Photo"
    case unknown = "Unknown"

    var icon: String {
        switch self {
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .uiMockup: return "rectangle.on.rectangle"
        case .chat: return "bubble.left.and.bubble.right"
        case .document: return "doc.text"
        case .meme: return "face.smiling"
        case .photo: return "photo"
        case .unknown: return "questionmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .code: return .green
        case .uiMockup: return .purple
        case .chat: return .blue
        case .document: return .orange
        case .meme: return .yellow
        case .photo: return .cyan
        case .unknown: return .gray
        }
    }
}

struct CategorizedFile {
    let url: URL
    var category: FileCategory
    var confidence: Float
    var detectedText: String?
}
