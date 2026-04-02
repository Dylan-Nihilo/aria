import Foundation

protocol ConversationService: Sendable {
    var bootstrapTurns: [ConversationTurn] { get }
    func fetchDailyTopics() async throws -> [ConversationTopic]
    func openingLine(for topic: ConversationTopic) async throws -> String
    func nextTurn(after existingTurnCount: Int) async throws -> ConversationTurn
}
