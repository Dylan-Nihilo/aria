import Foundation
import SwiftUI

@MainActor
final class AriaAppModel: ObservableObject {
    @Published var selectedSection: AppSection = .conversation
    @Published private(set) var status: AriaStatus = .idle
    @Published private(set) var displayMode: ConversationDisplayMode = .idle
    @Published private(set) var isConnected = true
    @Published private(set) var isProcessing = false
    @Published private(set) var activeTurn: ConversationTurn
    @Published private(set) var recentTurns: [ConversationTurn]
    @Published private(set) var journalStats: LearningJournalStats
    @Published private(set) var corrections: [EnglishCorrection]
    @Published private(set) var vocabulary: [VocabularyEntry]
    @Published private(set) var memories: [MemoryFact]
    @Published private(set) var displayedUserTranscript: String
    @Published private(set) var displayedReply: String
    @Published private(set) var activeCorrections: [EnglishCorrection]
    @Published private(set) var activeVocabulary: [VocabularyEntry]
    @Published private(set) var chatHistory: [RenderableMessage] = []

    private let service: ConversationService
    private var liveTurnIndex: Int

    init(service: ConversationService = MockConversationService()) {
        let initialTurns = service.bootstrapTurns.sorted { $0.timestamp < $1.timestamp }
        let initialTurn = initialTurns.last ?? .placeholder

        self.service = service
        self.recentTurns = initialTurns
        self.activeTurn = initialTurn
        self.journalStats = LearningJournalStats(correctionsCount: 0, newVocabularyCount: 0, accuracy: 100)
        self.corrections = []
        self.vocabulary = []
        self.memories = []
        self.displayedUserTranscript = ""
        self.displayedReply = ""
        self.activeCorrections = []
        self.activeVocabulary = []
        self.liveTurnIndex = initialTurns.count

        // Build chat history from bootstrap turns
        var history: [RenderableMessage] = []
        for (index, turn) in initialTurns.enumerated() {
            history.append(contentsOf: ConversationRenderMapper.settledMessages(turnIndex: index, turn: turn))
        }
        self.chatHistory = history

        rebuildDerivedState()
    }

    func select(section: AppSection) {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            selectedSection = section
        }
    }

    func triggerPrimaryAction() {
        if selectedSection != .conversation {
            select(section: .conversation)
            return
        }

        guard !isProcessing else {
            return
        }

        Task {
            await advanceConversation()
        }
    }

    var memoryInsight: String {
        let hasMovement = memories.contains { $0.category == .habit && $0.content.localizedCaseInsensitiveContains("gym") }
        let hasAtmosphere = memories.contains { $0.category == .preference && $0.content.localizedCaseInsensitiveContains("jazz") }
        let hasCuriosity = memories.contains { $0.content.localizedCaseInsensitiveContains("new places") || $0.content.localizedCaseInsensitiveContains("alley") }

        if hasMovement && hasAtmosphere {
            return "You seem most settled when discipline and quiet atmosphere show up on the same day."
        }

        if hasCuriosity {
            return "You sound happiest when a routine day turns into a small discovery."
        }

        return "Aria still needs a little more time with you before the larger patterns become obvious."
    }

    var recentContextTurns: [ConversationTurn] {
        Array(recentTurns.dropLast().suffix(3))
    }

    // Current streaming messages for the live turn
    var liveMessages: [RenderableMessage] {
        ConversationRenderMapper.liveMessages(
            turnIndex: liveTurnIndex,
            mode: displayMode,
            userTranscript: displayedUserTranscript,
            reply: displayedReply,
            corrections: activeCorrections,
            vocabulary: activeVocabulary
        )
    }

    // All messages: settled history + current live
    var allChatMessages: [RenderableMessage] {
        chatHistory + liveMessages
    }

    var isImmersiveConversation: Bool {
        displayMode.isConversation
    }

    private func advanceConversation() async {
        isProcessing = true
        isConnected = true
        status = .listening
        withAnimation(.easeInOut(duration: 0.42)) {
            displayMode = .conversation(.listening)
        }
        displayedUserTranscript = ""
        displayedReply = ""
        activeCorrections = []
        activeVocabulary = []

        do {
            let turn = try await service.nextTurn(after: recentTurns.count)
            try await reveal(turn.userTranscript, into: \.displayedUserTranscript, pace: .milliseconds(85))
            activeCorrections = turn.response.corrections
            try await Task.sleep(for: .milliseconds(280))
            status = .thinking
            withAnimation(.easeInOut(duration: 0.32)) {
                displayMode = .conversation(.thinking)
            }
            try await Task.sleep(for: .milliseconds(760))
            status = .speaking
            withAnimation(.easeInOut(duration: 0.32)) {
                displayMode = .conversation(.speaking)
            }
            activeVocabulary = turn.response.newVocabulary
            try await reveal(turn.response.reply, into: \.displayedReply, pace: .milliseconds(58))

            // Clear live state BEFORE freezing into history to prevent
            // duplicate messages in allChatMessages (settled + live)
            displayedUserTranscript = ""
            displayedReply = ""
            activeCorrections = []
            activeVocabulary = []

            // Freeze current turn into settled history
            recentTurns.append(turn)
            activeTurn = turn
            let settledMessages = ConversationRenderMapper.settledMessages(
                turnIndex: liveTurnIndex,
                turn: turn
            )
            chatHistory.append(contentsOf: settledMessages)
            liveTurnIndex += 1

            rebuildDerivedState()

            // Brief settle pause for smooth transition
            try await Task.sleep(for: .milliseconds(180))
            status = .idle
            withAnimation(.easeInOut(duration: 0.34)) {
                displayMode = .conversation(.settled)
            }
        } catch {
            isConnected = false
            status = .thinking
        }

        isProcessing = false
    }

    private func reveal(
        _ text: String,
        into keyPath: ReferenceWritableKeyPath<AriaAppModel, String>,
        pace: Duration
    ) async throws {
        self[keyPath: keyPath] = ""

        let words = text.split(separator: " ").map(String.init)
        for (index, word) in words.enumerated() {
            if Task.isCancelled {
                return
            }

            let separator = index == 0 ? "" : " "
            self[keyPath: keyPath] += "\(separator)\(word)"
            try await Task.sleep(for: pace)
        }
    }

    private func rebuildDerivedState() {
        corrections = recentTurns
            .flatMap(\.response.corrections)
            .sorted { $0.createdAt > $1.createdAt }

        vocabulary = deduplicatedVocabulary(from: recentTurns)
        memories = consolidatedMemories(from: recentTurns)
        journalStats = stats(from: recentTurns)
    }

    private func deduplicatedVocabulary(from turns: [ConversationTurn]) -> [VocabularyEntry] {
        var entriesByWord: [String: VocabularyEntry] = [:]

        for entry in turns.flatMap(\.response.newVocabulary) {
            let key = entry.word.lowercased()
            let existing = entriesByWord[key]

            if let existing, existing.masteryLevel >= entry.masteryLevel {
                continue
            }

            entriesByWord[key] = entry
        }

        return entriesByWord.values.sorted { lhs, rhs in
            if lhs.masteryLevel == rhs.masteryLevel {
                return lhs.createdAt > rhs.createdAt
            }

            return lhs.masteryLevel < rhs.masteryLevel
        }
    }

    private func consolidatedMemories(from turns: [ConversationTurn]) -> [MemoryFact] {
        var memoryByContent: [String: MemoryFact] = [:]

        for fact in turns.flatMap(\.response.memoryFacts) {
            let key = fact.content.lowercased()

            if let existing = memoryByContent[key] {
                memoryByContent[key] = MemoryFact(
                    id: existing.id,
                    category: existing.category,
                    content: existing.content,
                    confidence: max(existing.confidence, fact.confidence),
                    createdAt: min(existing.createdAt, fact.createdAt),
                    lastReferencedAt: max(existing.lastReferencedAt, fact.lastReferencedAt)
                )
            } else {
                memoryByContent[key] = fact
            }
        }

        return memoryByContent.values.sorted { lhs, rhs in
            if lhs.category == rhs.category {
                return lhs.confidence > rhs.confidence
            }

            return lhs.category.sortOrder < rhs.category.sortOrder
        }
    }

    private func stats(from turns: [ConversationTurn]) -> LearningJournalStats {
        let trackedWordCount = turns
            .map(\.userTranscript)
            .map { $0.split(whereSeparator: \.isWhitespace).count }
            .reduce(0, +)

        let correctionCount = turns.flatMap(\.response.corrections).count
        let vocabularyCount = turns.flatMap(\.response.newVocabulary).count
        let accuracyPenalty = trackedWordCount == 0 ? 0 : Int((Double(correctionCount) / Double(trackedWordCount)) * 100)
        let accuracy = max(78, 100 - accuracyPenalty)

        return LearningJournalStats(
            correctionsCount: correctionCount,
            newVocabularyCount: vocabularyCount,
            accuracy: accuracy
        )
    }
}
