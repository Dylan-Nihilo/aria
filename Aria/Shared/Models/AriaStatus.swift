import Foundation

enum AriaStatus: String, Sendable {
    case idle
    case listening
    case thinking
    case speaking

    var title: String {
        switch self {
        case .idle:
            return "Ready"
        case .listening:
            return "Listening"
        case .thinking:
            return "Thinking"
        case .speaking:
            return "Speaking"
        }
    }

    var detail: String {
        switch self {
        case .idle:
            return "Tap the mic when you want another exchange."
        case .listening:
            return "Catching the shape of your sentence."
        case .thinking:
            return "Reframing, correcting, and recalling context."
        case .speaking:
            return "Answering with teaching embedded in the reply."
        }
    }
}
