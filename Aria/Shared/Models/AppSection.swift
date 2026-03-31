import Foundation

enum AppSection: String, CaseIterable, Identifiable, Sendable {
    case journal
    case conversation
    case memory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .journal:
            return "Journal"
        case .conversation:
            return "Aria"
        case .memory:
            return "Memory"
        }
    }

    var systemImage: String {
        switch self {
        case .journal:
            return "book.closed"
        case .conversation:
            return "mic"
        case .memory:
            return "heart"
        }
    }
}
