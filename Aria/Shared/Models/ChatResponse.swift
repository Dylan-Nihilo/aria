import Foundation

struct ChatResponse: Codable, Hashable, Sendable {
    let reply: String
    let corrections: [EnglishCorrection]
    let newVocabulary: [VocabularyEntry]
    let memoryFacts: [MemoryFact]

    enum CodingKeys: String, CodingKey {
        case reply
        case corrections
        case newVocabulary = "new_vocabulary"
        case memoryFacts = "memory_facts"
    }
}

struct ConversationTurn: Identifiable, Hashable, Sendable {
    let id: UUID
    let userTranscript: String
    let response: ChatResponse
    let timestamp: Date

    init(
        id: UUID = UUID(),
        userTranscript: String,
        response: ChatResponse,
        timestamp: Date
    ) {
        self.id = id
        self.userTranscript = userTranscript
        self.response = response
        self.timestamp = timestamp
    }
}

extension ConversationTurn {
    static let placeholder = ConversationTurn(
        userTranscript: "Tap the mic when you want to start a new turn.",
        response: ChatResponse(
            reply: "I'm listening.",
            corrections: [],
            newVocabulary: [],
            memoryFacts: []
        ),
        timestamp: .now
    )
}
