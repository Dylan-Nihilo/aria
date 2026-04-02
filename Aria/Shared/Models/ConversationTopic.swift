import Foundation

enum TopicDifficulty: String, Codable, Sendable {
    case beginner
    case intermediate
    case advanced
}

struct ConversationTopic: Identifiable, Hashable, Sendable {
    let id: UUID
    let emoji: String
    let titleEN: String
    let titleZH: String
    let promptHint: String
    let systemContext: String
    let difficulty: TopicDifficulty

    init(
        id: UUID = UUID(),
        emoji: String,
        titleEN: String,
        titleZH: String,
        promptHint: String,
        systemContext: String,
        difficulty: TopicDifficulty
    ) {
        self.id = id
        self.emoji = emoji
        self.titleEN = titleEN
        self.titleZH = titleZH
        self.promptHint = promptHint
        self.systemContext = systemContext
        self.difficulty = difficulty
    }
}
