import SwiftUI

struct AnnotatedReplyView: View {
    let reply: String
    let vocabulary: [VocabularyEntry]

    private var tokens: [AnnotatedToken] {
        TokenAnnotator.makeTokens(reply: reply, vocabulary: vocabulary)
    }

    var body: some View {
        FlowLayout(spacing: 6, lineSpacing: 10) {
            ForEach(tokens) { token in
                VStack(alignment: .leading, spacing: 2) {
                    if let annotation = token.annotation {
                        Text(annotation)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(AriaTheme.mist)
                    }

                    Text(token.text)
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(AriaTheme.ink)
                        .underline(token.annotation != nil, pattern: .dash, color: AriaTheme.mist.opacity(0.55))
                }
            }
        }
    }
}

private struct AnnotatedToken: Identifiable {
    let id = UUID()
    let text: String
    let annotation: String?
}

private enum TokenAnnotator {
    static func makeTokens(reply: String, vocabulary: [VocabularyEntry]) -> [AnnotatedToken] {
        var annotationsByWord: [String: String] = [:]
        vocabulary.forEach { entry in
            annotationsByWord[normalize(entry.word)] = entry.definitionZH
        }

        var consumed: Set<String> = []

        return reply.split(separator: " ").map { chunk in
            let raw = String(chunk)
            let normalized = normalize(raw)

            if let annotation = annotationsByWord[normalized], consumed.contains(normalized) == false {
                consumed.insert(normalized)
                return AnnotatedToken(text: raw, annotation: annotation)
            }

            return AnnotatedToken(text: raw, annotation: nil)
        }
    }

    static func normalize(_ value: String) -> String {
        value
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))
    }
}

struct FlowLayout: Layout {
    let spacing: CGFloat
    let lineSpacing: CGFloat

    init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = makeFrames(for: subviews, maxWidth: proposal.width ?? .greatestFiniteMagnitude)
        let width = frames.map(\.maxX).max() ?? 0
        let height = frames.map(\.maxY).max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = makeFrames(for: subviews, maxWidth: bounds.width)
        for (index, frame) in frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func makeFrames(for subviews: Subviews, maxWidth: CGFloat) -> [CGRect] {
        let wrappingWidth = maxWidth.isFinite ? maxWidth : .greatestFiniteMagnitude
        var frames: [CGRect] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if currentX > 0 && currentX + size.width > wrappingWidth {
                currentX = 0
                currentY += rowHeight + lineSpacing
                rowHeight = 0
            }

            frames.append(CGRect(origin: CGPoint(x: currentX, y: currentY), size: size))
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return frames
    }
}
