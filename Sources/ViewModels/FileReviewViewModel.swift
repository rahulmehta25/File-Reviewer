import SwiftUI
import AppKit

class FileReviewViewModel: ObservableObject {
    @Published var mode: ReviewMode?
    @Published var files: [URL] = []
    @Published var reviewItems: [ReviewItem] = []
    @Published var currentItemIndex = 0
    @Published var currentGroupFileIndex: Int?
    @Published var isLoading = false
    @Published var keptCount = 0
    @Published var deletedCount = 0
    @Published var starredFiles: Set<URL> = []
    @Published var categorizedFiles: [URL: CategorizedFile] = [:]
    @Published var groups: [FileGroup] = []

    private let categorizationService = CategorizationService.shared
    private let groupingService = GroupingService.shared

    var currentFile: URL? {
        guard currentItemIndex < reviewItems.count else { return nil }
        switch reviewItems[currentItemIndex] {
        case .single(let url):
            return url
        case .group(let group):
            if let gi = currentGroupFileIndex, gi < group.files.count {
                return group.files[gi]
            }
            return group.primaryFile
        }
    }

    var currentItem: ReviewItem? {
        guard currentItemIndex < reviewItems.count else { return nil }
        return reviewItems[currentItemIndex]
    }

    var isInGroup: Bool {
        currentGroupFileIndex != nil
    }

    var remaining: Int {
        max(0, reviewItems.count - currentItemIndex)
    }

    var totalFileCount: Int {
        reviewItems.reduce(0) { count, item in
            switch item {
            case .single: return count + 1
            case .group(let g): return count + g.count
            }
        }
    }

    var isStarred: Bool {
        guard let url = currentFile else { return false }
        return starredFiles.contains(url)
    }

    func setMode(_ mode: ReviewMode) {
        self.mode = mode
        loadFiles()
    }

    func loadFiles() {
        guard let mode = mode else { return }
        isLoading = true
        currentItemIndex = 0
        currentGroupFileIndex = nil
        keptCount = 0
        deletedCount = 0
        categorizedFiles = [:]
        groups = []
        reviewItems = []

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let fileManager = FileManager.default
            var allFiles: [URL] = []

            switch mode {
            case .screenshots:
                if let desktop = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first {
                    allFiles += self?.findScreenshots(in: desktop) ?? []
                }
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

            allFiles.sort { url1, url2 in
                let date1 = (try? fileManager.attributesOfItem(atPath: url1.path)[.creationDate] as? Date) ?? Date.distantPast
                let date2 = (try? fileManager.attributesOfItem(atPath: url2.path)[.creationDate] as? Date) ?? Date.distantPast
                return date1 > date2
            }

            DispatchQueue.main.async {
                self?.files = allFiles
                self?.buildReviewItems()
                self?.isLoading = false
                self?.categorizeCurrentFile()
            }
        }
    }

    private func buildReviewItems() {
        groups = groupingService.groupFiles(files)
        var assignedURLs: Set<URL> = []
        var items: [ReviewItem] = []

        for group in groups {
            for url in group.files {
                assignedURLs.insert(url)
            }
        }

        for url in files {
            if assignedURLs.contains(url) {
                if let group = groups.first(where: { $0.primaryFile == url }) {
                    items.append(.group(group))
                }
            } else {
                items.append(.single(url))
            }
        }

        reviewItems = items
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

    // MARK: - Navigation

    func goToNext() {
        if let gi = currentGroupFileIndex,
           currentItemIndex < reviewItems.count,
           case .group(let group) = reviewItems[currentItemIndex],
           gi + 1 < group.files.count {
            currentGroupFileIndex = gi + 1
        } else {
            currentGroupFileIndex = nil
            if currentItemIndex + 1 <= reviewItems.count {
                currentItemIndex += 1
                keptCount += 1
            }
        }
        categorizeCurrentFile()
    }

    func goToPrevious() {
        if let gi = currentGroupFileIndex, gi > 0 {
            currentGroupFileIndex = gi - 1
        } else if currentGroupFileIndex != nil {
            currentGroupFileIndex = nil
        } else if currentItemIndex > 0 {
            currentItemIndex -= 1
        }
        categorizeCurrentFile()
    }

    func expandGroup() {
        guard currentItemIndex < reviewItems.count else { return }
        if case .group = reviewItems[currentItemIndex], currentGroupFileIndex == nil {
            currentGroupFileIndex = 0
        }
    }

    func collapseGroup() {
        currentGroupFileIndex = nil
    }

    func keepCurrent() {
        keptCount += 1
        advanceToNext()
    }

    func deleteCurrent() {
        guard let url = currentFile else { return }
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            deletedCount += 1
        } catch {
            print("Failed to delete: \(error)")
        }
        advanceToNext()
    }

    private func advanceToNext() {
        if let gi = currentGroupFileIndex,
           currentItemIndex < reviewItems.count,
           case .group(let group) = reviewItems[currentItemIndex],
           gi + 1 < group.files.count {
            currentGroupFileIndex = gi + 1
        } else {
            currentGroupFileIndex = nil
            currentItemIndex += 1
        }
        categorizeCurrentFile()
    }

    func toggleStar() {
        guard let url = currentFile else { return }
        if starredFiles.contains(url) {
            starredFiles.remove(url)
        } else {
            starredFiles.insert(url)
        }
    }

    func openInDefaultApp() {
        guard let url = currentFile else { return }
        NSWorkspace.shared.open(url)
    }

    func quickLookCurrent() {
        guard let url = currentFile else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    // MARK: - Categorization

    func categorizeCurrentFile() {
        guard let url = currentFile else { return }
        guard categorizedFiles[url] == nil else { return }
        categorizationService.categorize(url: url) { [weak self] result in
            self?.categorizedFiles[url] = result
        }
        prefetchCategories()
    }

    private func prefetchCategories() {
        let start = currentItemIndex + 1
        let end = min(start + 3, reviewItems.count)
        guard start < end else { return }
        for i in start..<end {
            let url = reviewItems[i].primaryURL
            if categorizedFiles[url] == nil {
                categorizationService.categorize(url: url) { [weak self] result in
                    self?.categorizedFiles[url] = result
                }
            }
        }
    }
}
