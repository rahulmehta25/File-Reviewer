import SwiftUI
import AppKit

struct AnnotationOverlayView: View {
    @ObservedObject var state: AnnotationState
    let imageURL: URL
    @State private var dragStart: CGPoint?
    @State private var textInput: String = ""

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { context, size in
                    for annotation in state.annotations {
                        drawAnnotation(annotation, in: &context, size: size)
                    }
                    if let active = state.activeAnnotation {
                        drawAnnotation(active, in: &context, size: size)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { value in
                            if state.currentTool == .text { return }
                            if dragStart == nil { dragStart = value.startLocation }
                            guard let start = dragStart else { return }
                            state.activeAnnotation = Annotation(
                                tool: state.currentTool,
                                startPoint: start,
                                endPoint: value.location,
                                color: state.currentColor,
                                lineWidth: state.lineWidth
                            )
                        }
                        .onEnded { _ in
                            if let annotation = state.activeAnnotation {
                                state.addAnnotation(annotation)
                            }
                            state.activeAnnotation = nil
                            dragStart = nil
                        }
                )
                .onTapGesture { location in
                    if state.currentTool == .text {
                        state.textPosition = location
                        state.isPlacingText = true
                    }
                }

                if state.isPlacingText {
                    TextField("Type here...", text: $textInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(state.currentColor)
                        .frame(width: 200)
                        .padding(4)
                        .background(Color.black.opacity(0.3))
                        .cornerRadius(4)
                        .position(state.textPosition)
                        .onSubmit {
                            if !textInput.isEmpty {
                                state.addAnnotation(Annotation(
                                    tool: .text,
                                    startPoint: state.textPosition,
                                    endPoint: state.textPosition,
                                    color: state.currentColor,
                                    text: textInput
                                ))
                            }
                            textInput = ""
                            state.isPlacingText = false
                        }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(state.isAnnotating)
    }

    private func drawAnnotation(_ annotation: Annotation, in context: inout GraphicsContext, size: CGSize) {
        switch annotation.tool {
        case .arrow:
            drawArrow(annotation, in: &context)
        case .rectangle:
            drawRectangle(annotation, in: &context)
        case .blur:
            drawBlurPlaceholder(annotation, in: &context)
        case .text:
            drawText(annotation, in: &context)
        }
    }

    private func drawArrow(_ a: Annotation, in context: inout GraphicsContext) {
        var path = Path()
        path.move(to: a.startPoint)
        path.addLine(to: a.endPoint)
        context.stroke(path, with: .color(a.color), lineWidth: a.lineWidth)

        let angle = atan2(a.endPoint.y - a.startPoint.y, a.endPoint.x - a.startPoint.x)
        let arrowLen: CGFloat = 15
        let arrowAngle: CGFloat = .pi / 6

        var arrowPath = Path()
        arrowPath.move(to: a.endPoint)
        arrowPath.addLine(to: CGPoint(
            x: a.endPoint.x - arrowLen * cos(angle - arrowAngle),
            y: a.endPoint.y - arrowLen * sin(angle - arrowAngle)
        ))
        arrowPath.move(to: a.endPoint)
        arrowPath.addLine(to: CGPoint(
            x: a.endPoint.x - arrowLen * cos(angle + arrowAngle),
            y: a.endPoint.y - arrowLen * sin(angle + arrowAngle)
        ))
        context.stroke(arrowPath, with: .color(a.color), lineWidth: a.lineWidth)
    }

    private func drawRectangle(_ a: Annotation, in context: inout GraphicsContext) {
        let rect = CGRect(
            x: min(a.startPoint.x, a.endPoint.x),
            y: min(a.startPoint.y, a.endPoint.y),
            width: abs(a.endPoint.x - a.startPoint.x),
            height: abs(a.endPoint.y - a.startPoint.y)
        )
        let path = Path(roundedRect: rect, cornerRadius: 2)
        context.stroke(path, with: .color(a.color), lineWidth: a.lineWidth)
    }

    private func drawBlurPlaceholder(_ a: Annotation, in context: inout GraphicsContext) {
        let rect = CGRect(
            x: min(a.startPoint.x, a.endPoint.x),
            y: min(a.startPoint.y, a.endPoint.y),
            width: abs(a.endPoint.x - a.startPoint.x),
            height: abs(a.endPoint.y - a.startPoint.y)
        )
        // Frosted glass placeholder during editing; real blur applied at export
        context.fill(Path(rect), with: .color(.gray.opacity(0.5)))

        // Pixelation grid effect
        let gridSize: CGFloat = 8
        var x = rect.minX
        while x < rect.maxX {
            var y = rect.minY
            while y < rect.maxY {
                let cellRect = CGRect(x: x, y: y, width: gridSize, height: gridSize)
                let opacity = Double.random(in: 0.3...0.7)
                context.fill(Path(cellRect), with: .color(.gray.opacity(opacity)))
                y += gridSize
            }
            x += gridSize
        }
    }

    private func drawText(_ a: Annotation, in context: inout GraphicsContext) {
        guard let text = a.text, !text.isEmpty else { return }
        let resolved = context.resolve(
            Text(text)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(a.color)
        )
        context.draw(resolved, at: a.startPoint, anchor: .topLeading)
    }
}

// MARK: - Annotation Toolbar

struct AnnotationToolbar: View {
    @ObservedObject var state: AnnotationState
    let imageURL: URL
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            ForEach(AnnotationTool.allCases, id: \.self) { tool in
                Button(action: { state.currentTool = tool }) {
                    Image(systemName: tool.icon)
                        .font(.title3)
                        .foregroundColor(state.currentTool == tool ? .white : .white.opacity(0.5))
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(state.currentTool == tool ? Color.blue.opacity(0.6) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }

            Divider().frame(height: 24).background(Color.white.opacity(0.3))

            ForEach([Color.red, Color.yellow, Color.green, Color.blue, Color.white], id: \.self) { color in
                Circle()
                    .fill(color)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Circle().stroke(
                            state.currentColor.description == color.description ? Color.white : Color.clear,
                            lineWidth: 2
                        )
                    )
                    .onTapGesture { state.currentColor = color }
            }

            Divider().frame(height: 24).background(Color.white.opacity(0.3))

            Button(action: state.undo) {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundColor(.white.opacity(state.annotations.isEmpty ? 0.3 : 0.8))
            }
            .buttonStyle(.plain)
            .disabled(state.annotations.isEmpty)

            Spacer()

            Button("Cancel") { onDismiss() }
                .buttonStyle(.bordered)

            Button("Export") { exportAnnotated() }
                .buttonStyle(.borderedProminent)
                .disabled(state.annotations.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.8))
    }

    private func exportAnnotated() {
        guard let originalImage = NSImage(contentsOf: imageURL) else { return }
        let imageSize = originalImage.size

        let exportImage = NSImage(size: imageSize)
        exportImage.lockFocus()

        originalImage.draw(in: CGRect(origin: .zero, size: imageSize))

        if let cgContext = NSGraphicsContext.current?.cgContext {
            for annotation in state.annotations {
                renderAnnotation(annotation, in: cgContext, imageSize: imageSize)
            }
        }

        exportImage.unlockFocus()

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let baseName = (imageURL.lastPathComponent as NSString).deletingPathExtension
        panel.nameFieldStringValue = "\(baseName)_annotated.png"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            guard let data = exportImage.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: data),
                  let pngData = bitmap.representation(using: .png, properties: [:]) else {
                let alert = NSAlert()
                alert.messageText = "Export Failed"
                alert.informativeText = "Could not generate PNG data from the annotated image."
                alert.alertStyle = .warning
                alert.runModal()
                return
            }
            do {
                try pngData.write(to: url)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Export Failed"
                alert.informativeText = "Could not save file: \(error.localizedDescription)"
                alert.alertStyle = .warning
                alert.runModal()
            }
        }
    }

    private func renderAnnotation(_ a: Annotation, in ctx: CGContext, imageSize: CGSize) {
        let nsColor = NSColor(a.color)
        ctx.setStrokeColor(nsColor.cgColor)
        ctx.setLineWidth(a.lineWidth)

        switch a.tool {
        case .arrow:
            ctx.move(to: scalePoint(a.startPoint, imageSize: imageSize))
            ctx.addLine(to: scalePoint(a.endPoint, imageSize: imageSize))
            ctx.strokePath()

            let sp = scalePoint(a.startPoint, imageSize: imageSize)
            let ep = scalePoint(a.endPoint, imageSize: imageSize)
            let angle = atan2(ep.y - sp.y, ep.x - sp.x)
            let arrowLen: CGFloat = 20
            let arrowAngle: CGFloat = .pi / 6

            ctx.move(to: ep)
            ctx.addLine(to: CGPoint(
                x: ep.x - arrowLen * cos(angle - arrowAngle),
                y: ep.y - arrowLen * sin(angle - arrowAngle)
            ))
            ctx.move(to: ep)
            ctx.addLine(to: CGPoint(
                x: ep.x - arrowLen * cos(angle + arrowAngle),
                y: ep.y - arrowLen * sin(angle + arrowAngle)
            ))
            ctx.strokePath()

        case .rectangle:
            let rect = scaledRect(from: a.startPoint, to: a.endPoint, imageSize: imageSize)
            ctx.stroke(rect)

        case .blur:
            let rect = scaledRect(from: a.startPoint, to: a.endPoint, imageSize: imageSize)
            if let cgImage = NSImage(contentsOf: imageURL)?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                let ciImage = CIImage(cgImage: cgImage).cropped(to: rect)
                let blurred = ciImage.applyingGaussianBlur(sigma: 20)
                let ciContext = CIContext()
                if let blurredCG = ciContext.createCGImage(blurred, from: rect) {
                    ctx.draw(blurredCG, in: rect)
                }
            }

        case .text:
            guard let text = a.text, !text.isEmpty else { return }
            let point = scalePoint(a.startPoint, imageSize: imageSize)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.boldSystemFont(ofSize: 24),
                .foregroundColor: nsColor
            ]
            ctx.saveGState()
            // Flip for text drawing (CGContext is flipped)
            ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            let attrString = NSAttributedString(string: text, attributes: attrs)
            let line = CTLineCreateWithAttributedString(attrString)
            ctx.textPosition = point
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }
    }

    private func scalePoint(_ point: CGPoint, imageSize: CGSize) -> CGPoint {
        // Annotation coordinates are in view space; scale to image space
        // For simplicity, use 1:1 mapping (works when view matches image)
        return point
    }

    private func scaledRect(from start: CGPoint, to end: CGPoint, imageSize: CGSize) -> CGRect {
        let s = scalePoint(start, imageSize: imageSize)
        let e = scalePoint(end, imageSize: imageSize)
        return CGRect(
            x: min(s.x, e.x),
            y: min(s.y, e.y),
            width: abs(e.x - s.x),
            height: abs(e.y - s.y)
        )
    }
}
