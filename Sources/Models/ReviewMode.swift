import Foundation

enum ReviewMode: String, CaseIterable {
    case screenshots = "Screenshots"
    case downloads = "Downloads"
    case all = "All Files"

    var icon: String {
        switch self {
        case .screenshots: return "camera.viewfinder"
        case .downloads: return "arrow.down.circle"
        case .all: return "folder"
        }
    }

    var extensions: [String] {
        switch self {
        case .screenshots:
            return ["png", "jpg", "jpeg", "gif", "webp", "heic"]
        case .downloads, .all:
            return ["png", "jpg", "jpeg", "gif", "webp", "heic", "pdf", "zip", "dmg", "pkg", "mov", "mp4", "mp3", "wav", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "csv"]
        }
    }
}
