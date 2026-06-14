import Foundation

enum GroupReason {
    case timeProximity
    case filenameSimilarity
}

struct FileGroup: Identifiable {
    let id = UUID()
    var files: [URL]
    var reason: GroupReason
    var label: String

    var primaryFile: URL { files.first ?? URL(fileURLWithPath: "/") }
    var count: Int { files.count }
}

enum ReviewItem: Identifiable {
    case single(URL)
    case group(FileGroup)

    var id: String {
        switch self {
        case .single(let url): return url.absoluteString
        case .group(let group): return group.id.uuidString
        }
    }

    var primaryURL: URL {
        switch self {
        case .single(let url): return url
        case .group(let group): return group.primaryFile
        }
    }
}
