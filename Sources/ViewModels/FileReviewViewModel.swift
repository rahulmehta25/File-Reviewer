import SwiftUI
import AppKit
import Quartz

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
    @Published var totalFilesFound = 0

    private let categorizationService = CategorizationService.shared
    private let groupingService = GroupingService.shared
    private let batchSize = 100
    private var loadedFileCount = 0

    // MARK: - Persistence

    private static let reviewedKey = "reviewedFilePaths"

    private var reviewedPaths: Set<String> {
        get {
            Set(UserDefaults.standard.stringArray(forKey: Self.reviewedKey) ?? [])
        }
        set {
            UserDefaults.standard.set(Array(newValue), forKey: Self.reviewedKey)
        }
    }

    private func markReviewed(_ url: URL) {
        var paths = reviewedPaths
        paths.insert(url.path)
        reviewedPaths = paths
    }

    func resetReviewHistory() {
        UserDefaults.standard.removeObject(forKey: Self.reviewedKey)
    }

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
        let loadedRemaining = max(0, reviewItems.count - currentItemIndex)
        let unloaded = files.count - loadedFileCount
        return loadedRemaining + unloaded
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
                    let picturesScreenshots = home.appendingPathComponent("Pictures/Screenshots")
                    if fileManager.fileExists(atPath: picturesScreenshots.path) {
                        allFiles += self?.findScreenshots(in: picturesScreenshots) ?? []
                    }
                }
                if let downloads = fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                    allFiles += self?.findScreenshots(in: downloads) ?? []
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

            // Deduplicate by path
            var seenPaths = Set<String>()
            allFiles = allFiles.filter { seenPaths.insert($0.path).inserted }

            // Filter out already reviewed files
            let reviewed = self?.reviewedPaths ?? []
            allFiles = allFiles.filter { !reviewed.contains($0.path) }

            allFiles.sort { url1, url2 in
                let date1 = (try? fileManager.attributesOfItem(atPath: url1.path)[.creationDate] as? Date) ?? Date.distantPast
                let date2 = (try? fileManager.attributesOfItem(atPath: url2.path)[.creationDate] as? Date) ?? Date.distantPast
                return date1 > date2
            }

            DispatchQueue.main.async {
                self?.files = allFiles
                self?.totalFilesFound = allFiles.count
                self?.loadedFileCount = 0
                self?.reviewItems = []
                self?.loadNextBatch()
                self?.isLoading = false
                self?.categorizeCurrentFile()
            }
        }
    }

    private func loadNextBatch() {
        let start = loadedFileCount
        let end = min(start + batchSize, files.count)
        guard start < end else { return }

        let batch = Array(files[start..<end])
        let batchGroups = groupingService.groupFiles(batch)
        var assignedURLs: Set<URL> = []

        for group in batchGroups {
            for url in group.files {
                assignedURLs.insert(url)
            }
        }

        for url in batch {
            if assignedURLs.contains(url) {
                if let group = batchGroups.first(where: { $0.primaryFile == url }) {
                    reviewItems.append(.group(group))
                    groups.append(group)
                }
            } else {
                reviewItems.append(.single(url))
            }
        }

        loadedFileCount = end
    }

    func loadMoreIfNeeded() {
        let threshold = 20
        let remainingLoaded = reviewItems.count - currentItemIndex
        if remainingLoaded < threshold && loadedFileCount < files.count {
            loadNextBatch()
        }
    }

    private func findScreenshots(in directory: URL) -> [URL] {
        let fileManager = FileManager.default
        let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "heic"]

        guard let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return contents.filter { url in
            let ext = url.pathExtension.lowercased()
            guard imageExtensions.contains(ext) else { return false }
            var isDirectory: ObjCBool = false
            fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
            return !isDirectory.boolValue
        }
    }

    private func findFiles(in directory: URL, extensions: [String]) -> [URL] {
        let fileManager = FileManager.default
        let extSet = Set(extensions)
        var results: [URL] = []

        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey, .fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        for case let url as URL in enumerator {
            var isDirectory: ObjCBool = false
            fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
            if isDirectory.boolValue { continue }
            let ext = url.pathExtension.lowercased()
            if extSet.isEmpty || extSet.contains(ext) {
                results.append(url)
            }
        }

        return results
    }

    // MARK: - Navigation

    func goToNext() {
        if let gi = currentGroupFileIndex,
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
        loadMoreIfNeeded()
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
        if case .group = reviewItems[currentItemIndex], currentGroupFileIndex == nil {
            currentGroupFileIndex = 0
        }
    }

    func collapseGroup() {
        currentGroupFileIndex = nil
    }

    func keepCurrent() {
        if let url = currentFile {
            markReviewed(url)
        }
        keptCount += 1
        advanceToNext()
    }

    func deleteCurrent() {
        guard let url = currentFile else { return }
        markReviewed(url)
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
           case .group(let group) = reviewItems[currentItemIndex],
           gi + 1 < group.files.count {
            currentGroupFileIndex = gi + 1
        } else {
            currentGroupFileIndex = nil
            currentItemIndex += 1
        }
        loadMoreIfNeeded()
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
