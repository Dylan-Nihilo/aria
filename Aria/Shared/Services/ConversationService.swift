import Foundation

protocol ConversationService: Sendable {
    var bootstrapTurns: [ConversationTurn] { get }
    func nextTurn(after existingTurnCount: Int) async throws -> ConversationTurn
}
