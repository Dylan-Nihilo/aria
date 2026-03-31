import Foundation

enum EnglishCorrectionType: String, Codable, CaseIterable, Hashable, Sendable {
    case grammar
    case vocabulary
    case pronunciation

    var label: String {
        rawValue.capitalized
    }
}

struct EnglishCorrection: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let original: String
    let corrected: String
    let type: EnglishCorrectionType
    let explanation: String
    let createdAt: Date
    let reviewCount: Int
    let nextReviewAt: Date

    init(
        id: UUID = UUID(),
        original: String,
        corrected: String,
        type: EnglishCorrectionType,
        explanation: String,
        createdAt: Date,
        reviewCount: Int,
        nextReviewAt: Date
    ) {
        self.id = id
        self.original = original
        self.corrected = corrected
        self.type = type
        self.explanation = explanation
        self.createdAt = createdAt
        self.reviewCount = reviewCount
        self.nextReviewAt = nextReviewAt
    }
}
