import Vision
import AppKit

class CategorizationService {
    static let shared = CategorizationService()
    private var cache: [URL: CategorizedFile] = [:]
    private let cacheQueue = DispatchQueue(label: "com.screenshotreviewer.categorization-cache")

    func categorize(url: URL, completion: @escaping (CategorizedFile) -> Void) {
        let cached = cacheQueue.sync { cache[url] }
        if let cached = cached {
            completion(cached)
            return
        }

        let ext = url.pathExtension.lowercased()
        let imageExts = ["png", "jpg", "jpeg", "gif", "webp", "heic"]
        guard imageExts.contains(ext) else {
            let result = CategorizedFile(url: url, category: .unknown, confidence: 0)
            cacheQueue.sync { cache[url] = result }
            completion(result)
            return
        }

        guard let nsImage = NSImage(contentsOf: url),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            let result = CategorizedFile(url: url, category: .unknown, confidence: 0)
            cacheQueue.sync { cache[url] = result }
            completion(result)
            return
        }

        let group = DispatchGroup()
        var recognizedText = ""
        var classificationLabels: [(String, Float)] = []

        group.enter()
        let textRequest = VNRecognizeTextRequest { request, _ in
            defer { group.leave() }
            guard let observations = request.results as? [VNRecognizedTextObservation] else { return }
            recognizedText = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = false

        group.enter()
        let classifyRequest = VNClassifyImageRequest { request, _ in
            defer { group.leave() }
            guard let observations = request.results as? [VNClassificationObservation] else { return }
            classificationLabels = observations.prefix(10).map { ($0.identifier, $0.confidence) }
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([textRequest, classifyRequest])

            group.notify(queue: .main) {
                guard let self = self else { return }
                let (category, confidence) = self.determineCategory(
                    text: recognizedText,
                    labels: classificationLabels,
                    filename: url.lastPathComponent
                )
                let result = CategorizedFile(
                    url: url,
                    category: category,
                    confidence: confidence,
                    detectedText: recognizedText.isEmpty ? nil : recognizedText
                )
                self.cacheQueue.sync { self.cache[url] = result }
                completion(result)
            }
        }
    }

    private func determineCategory(text: String, labels: [(String, Float)], filename: String) -> (FileCategory, Float) {
        let totalChars = text.count

        // 1. Code detection
        let codeIndicators = ["func ", "def ", "class ", "import ", "var ", "let ", "const ",
                              "return ", "if (", "for (", "while ", "->", "=>", "//", "/*",
                              "public ", "private ", "struct ", "();", "print(", "console."]
        let codeHits = codeIndicators.filter { text.contains($0) }.count
        let codeScore = Float(codeHits) / Float(codeIndicators.count)
        if codeScore > 0.1 && codeHits >= 3 { return (.code, min(codeScore * 3, 1.0)) }

        // 2. Chat detection
        let chatIndicators = ["sent", "delivered", "typing", "online", "ago", "AM", "PM",
                              "http", "://", "lol", "haha", "iMessage", "Messages"]
        let chatHits = chatIndicators.filter { text.contains($0) }.count
        let lines = text.split(separator: "\n")
        let shortLines = lines.filter { $0.count < 80 }
        let shortRatio = lines.isEmpty ? 0 : Float(shortLines.count) / Float(lines.count)
        if chatHits >= 2 && shortRatio > 0.6 { return (.chat, Float(chatHits) / 8.0) }

        // 3. Meme detection
        let textLines = text.split(separator: "\n")
        if totalChars > 0 && totalChars < 100 && textLines.count <= 4 {
            let hasSubject = labels.contains { id, conf in
                conf > 0.1 && (id.contains("animal") || id.contains("human") || id.contains("face"))
            }
            if hasSubject { return (.meme, 0.7) }
        }

        // 4. Document detection
        if totalChars > 500 { return (.document, 0.8) }

        // 5. UI Mockup detection
        let uiIndicators = ["button", "menu", "settings", "home", "profile", "search",
                            "login", "sign in", "sign up", "submit", "cancel", "save"]
        let uiHits = uiIndicators.filter { text.lowercased().contains($0) }.count
        if uiHits >= 2 { return (.uiMockup, Float(uiHits) / 6.0) }

        // 6. Photo detection via classification labels
        let photoLabels = ["animal", "plant", "flower", "sky", "landscape", "people",
                           "food", "building", "outdoor", "nature", "tree", "dog", "cat"]
        if let topLabel = labels.first,
           topLabel.1 > 0.3,
           photoLabels.contains(where: { topLabel.0.lowercased().contains($0) }),
           totalChars < 50 {
            return (.photo, topLabel.1)
        }

        // 7. Moderate text fallback
        if totalChars > 100 { return (.document, 0.5) }

        // 8. Low/no text with no strong classification
        if totalChars < 20 && !labels.isEmpty {
            return (.photo, 0.4)
        }

        return (.unknown, 0.3)
    }
}
