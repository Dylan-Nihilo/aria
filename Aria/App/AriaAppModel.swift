import Foundation
import SwiftUI

@MainActor
final class AriaAppModel: ObservableObject {
    @Published var selectedSection: AppSection = .conversation
    @Published private(set) var status: AriaStatus = .idle
    @Published private(set) var displayMode: SessionDisplayMode = .idle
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
    @Published private(set) var dailyTopics: [ConversationTopic] = []
    @Published private(set) var activeTopic: ConversationTopic?
    @Published private(set) var sessionTurnCount: Int = 0

    private let service: ConversationService
    private var liveTurnIndex: Int
    private var revealTask: Task<Void, Never>?
    private var inFlightTurn: ConversationTurn?

    init(service: ConversationService = LiveConversationService()) {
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

        // Load daily topics immediately
        Task { [weak self] in
            guard let self else { return }
            if let topics = try? await service.fetchDailyTopics() {
                self.dailyTopics = topics
            }

        }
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

        switch displayMode {
        case .idle:
            guard !isProcessing else { return }
            if let topic = dailyTopics.randomElement() {
                selectTopic(topic)
            }
        case .active(.listening):
            guard !isProcessing else { return }
            advanceTurn()
        case .active(.speaking):
            interruptSpeaking()
        case .active(.wrapUp):
            endSession()
        case .active(.aiOpening), .active(.thinking):
            return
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

    var isActiveSession: Bool {
        displayMode.isActive
    }

    func selectTopic(_ topic: ConversationTopic) {
        guard !isProcessing else { return }

        activeTopic = topic
        sessionTurnCount = 0
        isProcessing = true
        isConnected = true
        status = .speaking
        resetLiveState()

        withAnimation(.easeInOut(duration: 0.34)) {
            displayMode = .active(.aiOpening)
        }

        Task {
            do {
                let openingLine = try await service.openingLine(for: topic)
                let didFinishOpening = await reveal(
                    openingLine,
                    into: \.displayedReply,
                    pace: .milliseconds(62)
                )

                guard didFinishOpening else {
                    isProcessing = false
                    return
                }

                commitAssistantMessage(
                    openingLine,
                    id: "session-\(topic.id.uuidString)-opening-\(liveTurnIndex)"
                )
                resetLiveState()
                status = .listening

                withAnimation(.easeInOut(duration: 0.28)) {
                    displayMode = .active(.listening)
                }
            } catch {
                isConnected = false
                activeTopic = nil
                status = .idle
                withAnimation(.easeInOut(duration: 0.28)) {
                    displayMode = .idle
                }
            }

            isProcessing = false
        }
    }

    func advanceTurn() {
        guard activeTopic != nil, !isProcessing else { return }

        isProcessing = true
        isConnected = true
        status = .listening

        withAnimation(.easeInOut(duration: 0.42)) {
            displayMode = .active(.listening)
        }

        resetLiveState()

        Task {
            do {
                let turn = try await service.nextTurn(after: recentTurns.count)
                inFlightTurn = turn

                let didFinishTranscript = await reveal(
                    turn.userTranscript,
                    into: \.displayedUserTranscript,
                    pace: .milliseconds(85)
                )

                guard didFinishTranscript else {
                    isProcessing = false
                    return
                }

                activeCorrections = turn.response.corrections
                try? await Task.sleep(for: .milliseconds(280))
                guard inFlightTurn != nil else { return }

                status = .thinking
                withAnimation(.easeInOut(duration: 0.32)) {
                    displayMode = .active(.thinking)
                }

                try? await Task.sleep(for: .milliseconds(760))
                guard inFlightTurn != nil else { return }

                status = .speaking
                withAnimation(.easeInOut(duration: 0.32)) {
                    displayMode = .active(.speaking)
                }

                activeVocabulary = turn.response.newVocabulary
                let didFinishReply = await reveal(
                    turn.response.reply,
                    into: \.displayedReply,
                    pace: .milliseconds(58)
                )

                guard didFinishReply else {
                    return
                }

                onTurnComplete()
            } catch {
                isConnected = false
                inFlightTurn = nil
                status = .listening
                withAnimation(.easeInOut(duration: 0.28)) {
                    displayMode = .active(.listening)
                }
                isProcessing = false
            }
        }
    }

    func onTurnComplete() {
        guard let turn = inFlightTurn else {
            isProcessing = false
            return
        }

        completeSessionTurn(with: turn)
    }

    func interruptSpeaking() {
        guard case .active(.speaking) = displayMode, let turn = inFlightTurn else {
            return
        }

        revealTask?.cancel()
        revealTask = nil

        let committedReply = displayedReply.trimmingCharacters(in: .whitespacesAndNewlines)
        let partialTurn = ConversationTurn(
            id: turn.id,
            userTranscript: displayedUserTranscript.isEmpty ? turn.userTranscript : displayedUserTranscript,
            response: ChatResponse(
                reply: committedReply,
                corrections: turn.response.corrections,
                newVocabulary: turn.response.newVocabulary,
                memoryFacts: turn.response.memoryFacts
            ),
            timestamp: Date.now
        )

        completeSessionTurn(with: partialTurn)
    }

    func endSession() {
        revealTask?.cancel()
        revealTask = nil
        inFlightTurn = nil

        if case .active(.wrapUp) = displayMode {
            commitAssistantMessage(
                displayedReply,
                id: "session-\(liveTurnIndex)-wrapup-\(sessionTurnCount)"
            )
        }

        resetLiveState()
        activeTopic = nil
        sessionTurnCount = 0
        status = .idle
        isProcessing = false

        withAnimation(.easeInOut(duration: 0.34)) {
            displayMode = .idle
        }

        // Refresh topics for next session
        Task { [weak self] in
            guard let self else { return }
            if let topics = try? await service.fetchDailyTopics() {
                self.dailyTopics = topics
            }
        }
    }

    private func reveal(
        _ text: String,
        into keyPath: ReferenceWritableKeyPath<AriaAppModel, String>,
        pace: Duration
    ) async -> Bool {
        revealTask?.cancel()

        let task = Task { @MainActor [weak self] in
            guard let self else { return }

            self[keyPath: keyPath] = ""

            let words = text.split(separator: " ").map(String.init)
            for (index, word) in words.enumerated() {
                if Task.isCancelled {
                    return
                }

                let separator = index == 0 ? "" : " "
                self[keyPath: keyPath] += "\(separator)\(word)"

                do {
                    try await Task.sleep(for: pace)
                } catch {
                    return
                }
            }
        }

        revealTask = task
        await task.value
        revealTask = nil
        return !task.isCancelled
    }

    private func completeSessionTurn(with turn: ConversationTurn) {
        commitTurn(turn)
        inFlightTurn = nil
        sessionTurnCount += 1
        isProcessing = false

        if sessionTurnCount >= 6 {
            status = .wrappingUp
            displayedReply = makeWrapUpSummary()
            withAnimation(.easeInOut(duration: 0.32)) {
                displayMode = .active(.wrapUp)
            }
        } else {
            status = .listening
            withAnimation(.easeInOut(duration: 0.32)) {
                displayMode = .active(.listening)
            }
        }
    }

    private func commitTurn(_ turn: ConversationTurn) {
        resetLiveState()
        recentTurns.append(turn)
        activeTurn = turn
        chatHistory.append(contentsOf: ConversationRenderMapper.settledMessages(turnIndex: liveTurnIndex, turn: turn))
        liveTurnIndex += 1
        rebuildDerivedState()
    }

    private func commitAssistantMessage(_ text: String, id: String) {
        guard let message = ConversationRenderMapper.settledAssistantMessage(messageID: id, text: text) else {
            return
        }

        chatHistory.append(message)
    }

    private func resetLiveState() {
        displayedUserTranscript = ""
        displayedReply = ""
        activeCorrections = []
        activeVocabulary = []
    }

    private func makeWrapUpSummary() -> String {
        let sessionTurns = Array(recentTurns.suffix(sessionTurnCount))
        let correctionCount = sessionTurns.flatMap(\.response.corrections).count
        let vocabularyEntries = sessionTurns.flatMap(\.response.newVocabulary)
        let correctionFocus = sessionTurns.flatMap(\.response.corrections).last
        let vocabularyFocus = vocabularyEntries.last?.word
        let topicName = activeTopic?.titleEN ?? "today's topic"

        var summary = "Nice work on \(topicName). In \(sessionTurnCount) turns, you worked through \(correctionCount) correction"
        summary += correctionCount == 1 ? "" : "s"
        summary += " and picked up \(vocabularyEntries.count) new word"
        summary += vocabularyEntries.count == 1 ? "" : "s"
        summary += "."

        if let correctionFocus {
            summary += " Keep watching \"\(correctionFocus.corrected)\" when you want to replace \"\(correctionFocus.original)\"."
        }

        if let vocabularyFocus {
            summary += " Use \"\(vocabularyFocus)\" once more before the day ends."
        }

        return summary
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
