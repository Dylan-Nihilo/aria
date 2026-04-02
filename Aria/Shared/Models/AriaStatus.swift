import Foundation

enum AriaStatus: String, Sendable {
    case idle
    case listening
    case thinking
    case speaking
    case wrappingUp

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
        case .wrappingUp:
            return "Wrapping Up"
        }
    }

    var detail: String {
        switch self {
        case .idle:
            return "Tap the mic to pick a topic and start chatting."
        case .listening:
            return "Catching the shape of your sentence."
        case .thinking:
            return "Reframing, correcting, and recalling context."
        case .speaking:
            return "Answering with teaching embedded in the reply."
        case .wrappingUp:
            return "Summarizing what you practiced today."
        }
    }
}
