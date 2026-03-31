import Foundation

enum MemoryCategory: String, Codable, CaseIterable, Hashable, Sendable {
    case preference
    case lifeEvent = "life_event"
    case habit
    case relationship
    case emotion

    var title: String {
        switch self {
        case .preference:
            return "Preferences"
        case .lifeEvent:
            return "Life Events"
        case .habit:
            return "Habits"
        case .relationship:
            return "Relationships"
        case .emotion:
            return "Emotions"
        }
    }

    var sortOrder: Int {
        switch self {
        case .preference:
            return 0
        case .lifeEvent:
            return 1
        case .habit:
            return 2
        case .relationship:
            return 3
        case .emotion:
            return 4
        }
    }
}

struct MemoryFact: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let category: MemoryCategory
    let content: String
    let confidence: Double
    let createdAt: Date
    let lastReferencedAt: Date

    init(
        id: UUID = UUID(),
        category: MemoryCategory,
        content: String,
        confidence: Double,
        createdAt: Date,
        lastReferencedAt: Date
    ) {
        self.id = id
        self.category = category
        self.content = content
        self.confidence = confidence
        self.createdAt = createdAt
        self.lastReferencedAt = lastReferencedAt
    }
}
