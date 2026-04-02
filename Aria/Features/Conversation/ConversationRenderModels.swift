import Foundation

// MARK: - Session State

enum SessionPhase: String, Hashable, Sendable {
    case aiOpening
    case listening
    case thinking
    case speaking
    case wrapUp
}

enum SessionDisplayMode: Hashable, Sendable {
    case idle
    case active(SessionPhase)

    var isActive: Bool {
        if case .active = self {
            return true
        }
        return false
    }

    var phase: SessionPhase? {
        if case .active(let p) = self {
            return p
        }
        return nil
    }
}

// MARK: - Render Types

enum ConversationSpeaker: String, Hashable, Sendable {
    case assistant
    case user
}

enum ConversationMessagePresentation: String, Hashable, Sendable {
    case live
    case settled
}

enum ConversationTokenStyle: String, Hashable, Sendable {
    case plain
    case corrected
    case annotatable
}

struct RenderableToken: Identifiable, Hashable, Sendable {
    let id: String
    let style: ConversationTokenStyle
    let text: String
    let correctedText: String?
    let note: String?
}

struct RenderableMessage: Identifiable, Hashable, Sendable {
    let id: String
    let speaker: ConversationSpeaker
    let presentation: ConversationMessagePresentation
    let tokens: [RenderableToken]
}

// MARK: - Render Mapper

enum ConversationRenderMapper {

    // MARK: - Settled turn (history)

    static func settledMessages(
        turnIndex: Int,
        turn: ConversationTurn
    ) -> [RenderableMessage] {
        let prefix = "turn-\(turnIndex)"

        let userMsg = makeUserMessage(
            messageID: "\(prefix)-user",
            text: turn.userTranscript,
            presentation: .settled,
            corrections: turn.response.corrections
        )

        let assistantMsg = makeAssistantMessage(
            messageID: "\(prefix)-assistant",
            text: turn.response.reply,
            presentation: .settled,
            vocabulary: turn.response.newVocabulary
        )

        return [userMsg, assistantMsg].compactMap { $0 }
    }

    static func settledAssistantMessage(
        messageID: String,
        text: String,
        vocabulary: [VocabularyEntry] = []
    ) -> RenderableMessage? {
        makeAssistantMessage(
            messageID: messageID,
            text: text,
            presentation: .settled,
            vocabulary: vocabulary
        )
    }

    // MARK: - Live turn (currently streaming)

    static func liveMessages(
        turnIndex: Int,
        mode: SessionDisplayMode,
        userTranscript: String,
        reply: String,
        corrections: [EnglishCorrection],
        vocabulary: [VocabularyEntry]
    ) -> [RenderableMessage] {
        guard case .active(let phase) = mode else {
            return []
        }

        let prefix = "live-\(turnIndex)"

        switch phase {
        case .aiOpening:
            // AI speaks first — no user message yet
            let assistantMessage = makeAssistantMessage(
                messageID: "\(prefix)-assistant",
                text: reply,
                presentation: .live,
                vocabulary: []
            )
            return [assistantMessage].compactMap { $0 }

        case .listening, .thinking:
            let userMessage = makeUserMessage(
                messageID: "\(prefix)-user",
                text: userTranscript,
                presentation: phase == .listening ? .live : .settled,
                corrections: Array(corrections.prefix(2))
            )
            return [userMessage].compactMap { $0 }

        case .speaking:
            let userMessage = makeUserMessage(
                messageID: "\(prefix)-user",
                text: userTranscript,
                presentation: .settled,
                corrections: Array(corrections.prefix(2))
            )
            let assistantMessage = makeAssistantMessage(
                messageID: "\(prefix)-assistant",
                text: reply,
                presentation: .live,
                vocabulary: Array(vocabulary.prefix(2))
            )
            return [userMessage, assistantMessage].compactMap { $0 }

        case .wrapUp:
            // Show summary as assistant message
            let assistantMessage = makeAssistantMessage(
                messageID: "\(prefix)-wrapup",
                text: reply,
                presentation: .settled,
                vocabulary: []
            )
            return [assistantMessage].compactMap { $0 }
        }
    }

    // MARK: - Internal builders

    private static func makeUserMessage(
        messageID: String,
        text: String,
        presentation: ConversationMessagePresentation,
        corrections: [EnglishCorrection]
    ) -> RenderableMessage? {
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            return nil
        }

        return RenderableMessage(
            id: messageID,
            speaker: .user,
            presentation: presentation,
            tokens: makeUserTokens(
                messageID: messageID,
                text: text,
                corrections: corrections
            )
        )
    }

    private static func makeAssistantMessage(
        messageID: String,
        text: String,
        presentation: ConversationMessagePresentation,
        vocabulary: [VocabularyEntry]
    ) -> RenderableMessage? {
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            return nil
        }

        return RenderableMessage(
            id: messageID,
            speaker: .assistant,
            presentation: presentation,
            tokens: makeAssistantTokens(
                messageID: messageID,
                text: text,
                vocabulary: vocabulary
            )
        )
    }

    private static func makeUserTokens(
        messageID: String,
        text: String,
        corrections: [EnglishCorrection]
    ) -> [RenderableToken] {
        let correctionMap = Dictionary(
            uniqueKeysWithValues: corrections.map {
                (normalize($0.original), correctionDisplay(for: $0.corrected, rawWord: $0.original))
            }
        )

        var consumed: Set<String> = []

        return text.split(separator: " ").enumerated().map { index, chunk in
            let raw = String(chunk)
            let normalized = normalize(raw)

            if let corrected = correctionMap[normalized], consumed.contains(normalized) == false {
                consumed.insert(normalized)

                return RenderableToken(
                    id: "\(messageID)-\(index)",
                    style: .corrected,
                    text: raw,
                    correctedText: correctionDisplay(for: corrected, rawWord: raw),
                    note: nil
                )
            }

            return RenderableToken(
                id: "\(messageID)-\(index)",
                style: .plain,
                text: raw,
                correctedText: nil,
                note: nil
            )
        }
    }

    private static func makeAssistantTokens(
        messageID: String,
        text: String,
        vocabulary: [VocabularyEntry]
    ) -> [RenderableToken] {
        let annotationsByWord = Dictionary(
            uniqueKeysWithValues: vocabulary.map { (normalize($0.word), $0.definitionZH) }
        )

        var consumed: Set<String> = []

        return text.split(separator: " ").enumerated().map { index, chunk in
            let raw = String(chunk)
            let normalized = normalize(raw)

            if let note = annotationsByWord[normalized], consumed.contains(normalized) == false {
                consumed.insert(normalized)

                return RenderableToken(
                    id: "\(messageID)-\(index)",
                    style: .annotatable,
                    text: raw,
                    correctedText: nil,
                    note: note
                )
            }

            return RenderableToken(
                id: "\(messageID)-\(index)",
                style: .plain,
                text: raw,
                correctedText: nil,
                note: nil
            )
        }
    }

    private static func correctionDisplay(for corrected: String, rawWord: String) -> String {
        corrected + trailingPunctuation(in: rawWord)
    }

    private static func trailingPunctuation(in value: String) -> String {
        let punctuation = CharacterSet.punctuationCharacters.union(.symbols)
        var suffix = ""
        var index = value.endIndex

        while index > value.startIndex {
            let previousIndex = value.index(before: index)
            let character = value[previousIndex]
            let isPunctuation = character.unicodeScalars.allSatisfy { punctuation.contains($0) }

            guard isPunctuation else {
                break
            }

            suffix = String(character) + suffix
            index = previousIndex
        }

        return suffix
    }

    private static func normalize(_ value: String) -> String {
        value
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))
    }
}
