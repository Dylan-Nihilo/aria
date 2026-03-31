import SwiftUI

struct CorrectionFlowView: View {
    let transcript: String
    let corrections: [EnglishCorrection]

    private var tokens: [TranscriptToken] {
        CorrectionAnnotator.makeTokens(transcript: transcript, corrections: corrections)
    }

    var body: some View {
        FlowLayout(spacing: 6, lineSpacing: 10) {
            ForEach(tokens) { token in
                switch token.kind {
                case .plain(let word):
                    Text(word)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(AriaTheme.slate)
                case .correction(let original, let corrected):
                    HStack(spacing: 4) {
                        Text(original)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(AriaTheme.mist)
                            .strikethrough()

                        Text("->")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AriaTheme.mist)

                        Text(corrected)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(AriaTheme.ink)
                    }
                }
            }
        }
    }
}

private struct TranscriptToken: Identifiable {
    enum Kind {
        case plain(String)
        case correction(original: String, corrected: String)
    }

    let id = UUID()
    let kind: Kind
}

private enum CorrectionAnnotator {
    static func makeTokens(transcript: String, corrections: [EnglishCorrection]) -> [TranscriptToken] {
        let correctionMap = Dictionary(uniqueKeysWithValues: corrections.map { (normalize($0.original), $0.corrected) })
        var consumed: Set<String> = []

        return transcript.split(separator: " ").map { chunk in
            let raw = String(chunk)
            let normalized = normalize(raw)

            if let corrected = correctionMap[normalized], consumed.contains(normalized) == false {
                consumed.insert(normalized)
                return TranscriptToken(kind: .correction(original: raw, corrected: corrected))
            }

            return TranscriptToken(kind: .plain(raw))
        }
    }

    static func normalize(_ value: String) -> String {
        value
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))
    }
}
