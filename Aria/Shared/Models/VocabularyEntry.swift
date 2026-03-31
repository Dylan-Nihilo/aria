import Foundation

struct VocabularyEntry: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let word: String
    let phonetic: String
    let definitionEN: String
    let definitionZH: String
    let contextSentence: String
    let masteryLevel: Int
    let nextReviewAt: Date
    let createdAt: Date

    init(
        id: UUID = UUID(),
        word: String,
        phonetic: String,
        definitionEN: String,
        definitionZH: String,
        contextSentence: String,
        masteryLevel: Int,
        nextReviewAt: Date,
        createdAt: Date
    ) {
        self.id = id
        self.word = word
        self.phonetic = phonetic
        self.definitionEN = definitionEN
        self.definitionZH = definitionZH
        self.contextSentence = contextSentence
        self.masteryLevel = masteryLevel
        self.nextReviewAt = nextReviewAt
        self.createdAt = createdAt
    }
}
