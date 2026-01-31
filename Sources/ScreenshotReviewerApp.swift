import SwiftUI
import AppKit
import QuickLookThumbnailing

@main
struct ScreenshotReviewerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 900, minHeight: 650)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}

// MARK: - Review Mode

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

struct ContentView: View {
    @StateObject private var viewModel = FileReviewViewModel()
    @State private var selectedMode: ReviewMode = .screenshots
    
    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [Color(hex: "1a1a2e"), Color(hex: "16213e")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            if viewModel.mode == nil {
                ModeSelectionView(onSelect: { mode in
                    viewModel.setMode(mode)
                })
            } else if viewModel.isLoading {
                LoadingView()
            } else if viewModel.files.isEmpty {
                EmptyStateView(
                    mode: viewModel.mode ?? .screenshots,
                    onRefresh: { viewModel.loadFiles() },
                    onBack: { viewModel.mode = nil }
                )
            } else if viewModel.currentIndex >= viewModel.files.count {
                CompletedView(
                    kept: viewModel.keptCount,
                    deleted: viewModel.deletedCount,
                    onStartOver: { viewModel.mode = nil }
                )
            } else {
                ReviewView(viewModel: viewModel)
            }
        }
    }
}

// MARK: - Mode Selection

struct ModeSelectionView: View {
    let onSelect: (ReviewMode) -> Void
    
    var body: some View {
        VStack(spacing: 32) {
            // Header
            VStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 48))
                    .foregroundStyle(.linearGradient(
                        colors: [.purple, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                
                Text("File Reviewer")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Clean up your files quickly")
                    .font(.title3)
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(.bottom, 20)
            
            // Mode buttons
            HStack(spacing: 24) {
                ForEach(ReviewMode.allCases, id: \.self) { mode in
                    ModeButton(mode: mode) {
                        onSelect(mode)
                    }
                }
            }
            
            // Keyboard hints
            Text("Use ⏎ to keep, ⌫ to delete")
                .font(.caption)
                .foregroundColor(.white.opacity(0.4))
                .padding(.top, 20)
        }
    }
}

struct ModeButton: View {
    let mode: ReviewMode
    let action: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 16) {
                Image(systemName: mode.icon)
                    .font(.system(size: 40))
                
                Text(mode.rawValue)
                    .font(.headline)
            }
            .foregroundColor(.white)
            .frame(width: 160, height: 140)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(isHovering ? Color.white.opacity(0.2) : Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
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

// MARK: - View Model

class FileReviewViewModel: ObservableObject {
    @Published var mode: ReviewMode?
    @Published var files: [URL] = []
    @Published var currentIndex = 0
    @Published var isLoading = false
    @Published var keptCount = 0
    @Published var deletedCount = 0
    
    var currentFile: URL? {
        guard currentIndex < files.count else { return nil }
        return files[currentIndex]
    }
    
    var remaining: Int {
        max(0, files.count - currentIndex)
    }
    
    func setMode(_ mode: ReviewMode) {
        self.mode = mode
        loadFiles()
    }
    
    func loadFiles() {
        guard let mode = mode else { return }
        isLoading = true
        currentIndex = 0
        keptCount = 0
        deletedCount = 0
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let fileManager = FileManager.default
            var allFiles: [URL] = []
            
            switch mode {
            case .screenshots:
                // Check Desktop
                if let desktop = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first {
                    allFiles += self?.findScreenshots(in: desktop) ?? []
                }
                // Check Screenshots folder
                if let home = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first?.deletingLastPathComponent() {
                    let screenshotsFolder = home.appendingPathComponent("Screenshots")
                    if fileManager.fileExists(atPath: screenshotsFolder.path) {
                        allFiles += self?.findScreenshots(in: screenshotsFolder) ?? []
                    }
                }
                
            case .downloads:
                if let downloads = fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                    allFiles += self?.findFiles(in: downloads, extensions: mode.extensions) ?? []
                }
                
            case .all:
                if let desktop = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first {
                    allFiles += self?.findFiles(in: desktop, extensions: mode.extensions) ?? []
                }
                if let downloads = fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                    allFiles += self?.findFiles(in: downloads, extensions: mode.extensions) ?? []
                }
            }
            
            // Sort by date (newest first)
            allFiles.sort { url1, url2 in
                let date1 = (try? fileManager.attributesOfItem(atPath: url1.path)[.creationDate] as? Date) ?? Date.distantPast
                let date2 = (try? fileManager.attributesOfItem(atPath: url2.path)[.creationDate] as? Date) ?? Date.distantPast
                return date1 > date2
            }
            
            DispatchQueue.main.async {
                self?.files = allFiles
                self?.isLoading = false
            }
        }
    }
    
    private func findScreenshots(in directory: URL) -> [URL] {
        let fileManager = FileManager.default
        guard let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        
        return contents.filter { url in
            let name = url.lastPathComponent.lowercased()
            let ext = url.pathExtension.lowercased()
            
            let isScreenshot = name.contains("screenshot") || 
                               name.contains("screen shot") ||
                               name.hasPrefix("cleanshot") ||
                               name.hasPrefix("snip")
            let isImage = ["png", "jpg", "jpeg", "gif", "webp", "heic"].contains(ext)
            
            return isScreenshot && isImage
        }
    }
    
    private func findFiles(in directory: URL, extensions: [String]) -> [URL] {
        let fileManager = FileManager.default
        guard let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        
        return contents.filter { url in
            let ext = url.pathExtension.lowercased()
            var isDirectory: ObjCBool = false
            fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
            return !isDirectory.boolValue && (extensions.isEmpty || extensions.contains(ext))
        }
    }
    
    func keepCurrent() {
        keptCount += 1
        currentIndex += 1
    }
    
    func deleteCurrent() {
        guard let url = currentFile else { return }
        
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            deletedCount += 1
        } catch {
            print("Failed to delete: \(error)")
        }
        
        currentIndex += 1
    }
}

// MARK: - Review View

struct ReviewView: View {
    @ObservedObject var viewModel: FileReviewViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: { viewModel.mode = nil }) {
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
                
                Text("\(viewModel.currentIndex + 1) / \(viewModel.files.count)")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Spacer()
                
                Text("\(viewModel.remaining) remaining")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding()
            .background(Color.black.opacity(0.3))
            
            // Preview - use id to force refresh when file changes
            if let url = viewModel.currentFile {
                FilePreviewView(url: url)
                    .id(url) // Force view recreation when URL changes
            }
            
            // File info
            if let url = viewModel.currentFile {
                FileInfoBar(url: url)
            }
            
            // Action buttons
            HStack(spacing: 40) {
                ActionButton(
                    icon: "trash.fill",
                    label: "Delete",
                    shortcut: "⌫",
                    color: .red,
                    action: viewModel.deleteCurrent
                )
                .keyboardShortcut(.delete, modifiers: [])
                
                ActionButton(
                    icon: "checkmark.circle.fill",
                    label: "Keep",
                    shortcut: "⏎",
                    color: .green,
                    action: viewModel.keepCurrent
                )
                .keyboardShortcut(.return, modifiers: [])
            }
            .padding(.vertical, 24)
            .background(Color.black.opacity(0.3))
        }
    }
}

struct FilePreviewView: View {
    let url: URL
    @StateObject private var loader = ThumbnailLoader()
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                if isImage {
                    // Direct image display for image files
                    if let nsImage = NSImage(contentsOf: url) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                    }
                } else if let thumbnail = loader.thumbnail {
                    // QuickLook thumbnail for other files
                    Image(nsImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                        .cornerRadius(8)
                        .shadow(color: .black.opacity(0.3), radius: 10)
                } else if loader.isLoading {
                    // Loading state
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                            .tint(.white)
                        Text("Loading preview...")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.5))
                    }
                } else {
                    // Fallback to file icon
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

class ThumbnailLoader: ObservableObject {
    @Published var thumbnail: NSImage?
    @Published var isLoading = false
    private var currentURL: URL?
    
    func load(url: URL, size: CGSize) {
        // Reset state for new file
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
        
        QLThumbnailGenerator.shared.generateRepresentations(for: request) { [weak self] representation, type, error in
            DispatchQueue.main.async {
                // Only update if this is still the current file
                guard self?.currentURL == url else { return }
                
                if let representation = representation {
                    self?.thumbnail = representation.nsImage
                }
                self?.isLoading = false
            }
        }
    }
}

struct FileInfoBar: View {
    let url: URL
    
    var fileSize: String {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else { return "" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
    
    var body: some View {
        HStack {
            Text(url.lastPathComponent)
                .font(.system(.body, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))
                .lineLimit(1)
            
            Spacer()
            
            Text(fileSize)
                .font(.caption)
                .foregroundColor(.white.opacity(0.5))
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.2))
    }
}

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

// MARK: - Supporting Views

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.white)
            Text("Finding files...")
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

struct EmptyStateView: View {
    let mode: ReviewMode
    let onRefresh: () -> Void
    let onBack: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "tray")
                .font(.system(size: 64))
                .foregroundColor(.white.opacity(0.3))
            
            Text("No \(mode.rawValue.lowercased()) found")
                .font(.title2)
                .foregroundColor(.white.opacity(0.7))
            
            HStack(spacing: 16) {
                Button("Back") { onBack() }
                    .buttonStyle(.bordered)
                
                Button("Refresh") { onRefresh() }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.top)
        }
    }
}

struct CompletedView: View {
    let kept: Int
    let deleted: Int
    let onStartOver: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "sparkles")
                .font(.system(size: 64))
                .foregroundStyle(.linearGradient(
                    colors: [.green, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            
            Text("All done!")
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(.white)
            
            HStack(spacing: 40) {
                StatBox(value: kept, label: "Kept", color: .green)
                StatBox(value: deleted, label: "Deleted", color: .red)
            }
            
            Button("Review More") {
                onStartOver()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top)
        }
    }
}

struct StatBox: View {
    let value: Int
    let label: String
    let color: Color
    
    var body: some View {
        VStack {
            Text("\(value)")
                .font(.system(size: 48, weight: .bold))
                .foregroundColor(color)
            Text(label)
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}
