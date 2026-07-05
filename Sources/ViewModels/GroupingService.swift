import Foundation

class GroupingService {
    static let shared = GroupingService()

    func groupFiles(_ files: [URL]) -> [FileGroup] {
        var groups: [FileGroup] = []
        var assigned: Set<URL> = []

        let sorted = files.sorted { url1, url2 in
            creationDate(of: url1) < creationDate(of: url2)
        }

        // Pass 1: Time proximity (within 30 seconds)
        var i = 0
        while i < sorted.count {
            guard !assigned.contains(sorted[i]) else { i += 1; continue }
            var cluster = [sorted[i]]
            var j = i + 1
            while j < sorted.count {
                guard !assigned.contains(sorted[j]) else { j += 1; continue }
                guard let lastInCluster = cluster.last else { j += 1; continue }
                let timeDiff = abs(creationDate(of: sorted[j]).timeIntervalSince(creationDate(of: lastInCluster)))
                if timeDiff < 30 {
                    cluster.append(sorted[j])
                }
                j += 1
            }
            if cluster.count > 1 {
                let group = FileGroup(
                    files: cluster,
                    reason: .timeProximity,
                    label: "\(cluster.count) taken together"
                )
                groups.append(group)
                assigned.formUnion(cluster)
            }
            i += 1
        }

        // Pass 2: Filename prefix similarity
        let ungrouped = files.filter { !assigned.contains($0) }
        let prefixGroups = Dictionary(grouping: ungrouped) { url -> String in
            extractPrefix(from: url.lastPathComponent)
        }.filter { $0.value.count > 1 }

        for (prefix, urls) in prefixGroups {
            let displayPrefix = prefix.count > 20 ? String(prefix.prefix(20)) + "..." : prefix
            let group = FileGroup(
                files: urls,
                reason: .filenameSimilarity,
                label: "\(urls.count) files: \(displayPrefix)"
            )
            groups.append(group)
        }

        return groups
    }

    private func extractPrefix(from filename: String) -> String {
        let name = (filename as NSString).deletingPathExtension
        let cleaned = name.replacingOccurrences(
            of: "\\s*\\d{4}-\\d{2}-\\d{2}.*",
            with: "",
            options: .regularExpression
        ).trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? filename : cleaned
    }

    private func creationDate(of url: URL) -> Date {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.creationDate] as? Date) ?? .distantPast
    }
}
