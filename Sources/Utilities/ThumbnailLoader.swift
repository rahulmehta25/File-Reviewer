import SwiftUI
import QuickLookThumbnailing
import AppKit

class ThumbnailLoader: ObservableObject {
    @Published var thumbnail: NSImage?
    @Published var isLoading = false
    private var currentURL: URL?

    func load(url: URL, size: CGSize) {
        currentURL = url
        thumbnail = nil
        isLoading = true

        let scale = NSScreen.main?.backingScaleFactor ?? 2.0
        let thumbnailSize = CGSize(
            width: min(size.width, 800) * scale,
            height: min(size.height, 600) * scale
        )

        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: thumbnailSize,
            scale: scale,
            representationTypes: .all
        )

        QLThumbnailGenerator.shared.generateRepresentations(for: request) { [weak self] representation, _, _ in
            DispatchQueue.main.async {
                guard self?.currentURL == url else { return }
                if let representation = representation {
                    self?.thumbnail = representation.nsImage
                }
                self?.isLoading = false
            }
        }
    }
}
