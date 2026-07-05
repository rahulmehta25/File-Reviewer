import SwiftUI
import QuickLookThumbnailing
import AppKit

struct FilePreviewView: View {
    let url: URL
    @StateObject private var loader = ThumbnailLoader()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if isImage {
                    if let nsImage = NSImage(contentsOf: url) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                    } else {
                        VStack(spacing: 16) {
                            Image(systemName: "photo.badge.exclamationmark")
                                .font(.system(size: 48))
                                .foregroundColor(.white.opacity(0.3))
                            Text("Unable to load image")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                } else if let thumbnail = loader.thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                        .cornerRadius(8)
                        .shadow(color: .black.opacity(0.3), radius: 10)
                } else if loader.isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                            .tint(.white)
                        Text("Loading preview...")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.5))
                    }
                } else {
                    VStack(spacing: 16) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 120, height: 120)

                        Text(url.pathExtension.uppercased())
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                if !isImage {
                    loader.load(url: url, size: geo.size)
                }
            }
        }
    }

    var isImage: Bool {
        ["png", "jpg", "jpeg", "gif", "webp", "heic"].contains(url.pathExtension.lowercased())
    }
}
