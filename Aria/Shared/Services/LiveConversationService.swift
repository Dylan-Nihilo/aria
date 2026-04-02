import Foundation

// MARK: - LLM Response DTOs (simplified, no local metadata)

private struct LLMChatResponse: Decodable {
    let reply: String
    let corrections: [LLMCorrection]
    let new_vocabulary: [LLMVocabulary]
    let memory_facts: [LLMMemoryFact]
}

private struct LLMCorrection: Decodable {
    let original: String
    let corrected: String
    let type: String          // "grammar" | "vocabulary" | "pronunciation"
    let explanation: String
}

private struct LLMVocabulary: Decodable {
    let word: String
    let phonetic: String
    let definition_en: String
    let definition_zh: String
    let context_sentence: String
}

private struct LLMMemoryFact: Decodable {
    let category: String      // "preference" | "life_event" | "habit" | "relationship" | "emotion"
    let content: String
    let confidence: Double
}

// MARK: - OpenAI-compatible API types

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [APIMessage]
    let temperature: Double
    let response_format: ResponseFormat?

    struct ResponseFormat: Encodable {
        let type: String
    }
}

private struct APIMessage: Encodable {
    let role: String
    let content: String
}

private struct ChatCompletionResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: MessageContent
    }

    struct MessageContent: Decodable {
        let content: String?
    }
}

// MARK: - LiveConversationService

struct LiveConversationService: ConversationService, Sendable {

    let bootstrapTurns: [ConversationTurn]

    private let baseURL: String
    private let apiKey: String
    private let model: String
    private let reviewScheduler: ReviewScheduler
    private let mockTranscripts: [String]

    init(
        baseURL: String = "https://yunwu.ai/v1",
        apiKey: String = "sk-eAa53830h3A5JHuGc1An2qScectaLv39fVwlTPknhG6wIpTL",
        model: String = "gpt-4o-mini",
        reviewScheduler: ReviewScheduler = ReviewScheduler()
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.reviewScheduler = reviewScheduler
        self.bootstrapTurns = []

        // Mock user transcripts until STT is integrated
        self.mockTranscripts = [
            "I go to a new coffee shop yesterday and the latte was really good.",
            "My friend recommend me a book but I don't have time to reading it.",
            "I think travel to Japan is very excited because the food is amazing.",
            "Yesterday I cooking dinner for my family and everyone say it taste great.",
            "I want to improve my English because I need it for my new work.",
            "Last weekend I go hiking with friends, the view was very beauty.",
            "I always forget to bring umbrella when it is raining outside.",
            "My boss ask me to give presentation next week, I feel very nervous.",
        ]
    }

    func fetchDailyTopics() async throws -> [ConversationTopic] {
        // Hardcoded for now — could be LLM-generated later
        [
            ConversationTopic(
                emoji: "☀️",
                titleEN: "Morning Routines",
                titleZH: "晨间习惯",
                promptHint: "Talk about how you begin the day, even on rushed mornings.",
                systemContext: "Guide the learner through daily habit vocabulary, sequencing language, and gentle tense corrections.",
                difficulty: .beginner
            ),
            ConversationTopic(
                emoji: "🎒",
                titleEN: "Weekend Plans",
                titleZH: "周末安排",
                promptHint: "Describe a relaxed plan, a social outing, or something spontaneous.",
                systemContext: "Focus on future plans, invitations, and natural conversational follow-up questions.",
                difficulty: .intermediate
            ),
            ConversationTopic(
                emoji: "🍳",
                titleEN: "Food and Cooking",
                titleZH: "食物与烹饪",
                promptHint: "Share a favorite dish, a recipe, or a kitchen disaster worth retelling.",
                systemContext: "Encourage sensory detail, preference language, and practical cooking vocabulary.",
                difficulty: .beginner
            ),
            ConversationTopic(
                emoji: "✈️",
                titleEN: "Travel Dreams",
                titleZH: "旅行梦想",
                promptHint: "Talk about a place you want to visit and the feeling you're chasing there.",
                systemContext: "Push descriptive language, imagination, and reflective speaking about future travel.",
                difficulty: .advanced
            )
        ]
    }

    func openingLine(for topic: ConversationTopic) async throws -> String {
        let systemPrompt = """
        You are Aria, a warm and thoughtful English conversation tutor for Chinese-speaking learners. \
        You open conversations with a single natural, inviting question that gently guides the learner \
        into the topic. Keep it under 30 words. Do not use bullet points or lists. Sound human, not robotic.
        """

        let userPrompt = """
        Topic: \(topic.titleEN)
        Context: \(topic.systemContext)
        Hint: \(topic.promptHint)

        Generate one opening line to start the conversation.
        """

        let response = try await chatCompletion(
            system: systemPrompt,
            user: userPrompt,
            jsonMode: false,
            temperature: 0.85
        )

        return response.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: "\"")))
    }

    func nextTurn(after existingTurnCount: Int) async throws -> ConversationTurn {
        let transcript = mockTranscripts[existingTurnCount % mockTranscripts.count]
        let response = try await analyzeAndRespond(userTranscript: transcript)

        return ConversationTurn(
            userTranscript: transcript,
            response: response,
            timestamp: .now
        )
    }

    // MARK: - Core LLM interaction

    private func analyzeAndRespond(userTranscript: String) async throws -> ChatResponse {
        let systemPrompt = """
        You are Aria, a patient English conversation tutor for Chinese speakers. \
        The learner just said something in English. Your job:

        1. **Reply** naturally to what they said (1-2 sentences, warm and conversational).
        2. **Correct** any grammar, vocabulary, or pronunciation errors (be specific but kind).
        3. **Teach** 1-2 new vocabulary words that fit the context (with phonetic, EN/ZH definitions, and a context sentence).
        4. **Remember** 0-2 personal facts about the learner (preferences, habits, emotions, relationships, life events).

        Respond ONLY with valid JSON matching this exact schema:
        {
          "reply": "your conversational response",
          "corrections": [
            {"original": "wrong word", "corrected": "right word", "type": "grammar|vocabulary|pronunciation", "explanation": "brief explanation"}
          ],
          "new_vocabulary": [
            {"word": "example", "phonetic": "/ɪɡˈzæm.pəl/", "definition_en": "English definition", "definition_zh": "中文释义", "context_sentence": "A sentence using this word"}
          ],
          "memory_facts": [
            {"category": "preference|life_event|habit|relationship|emotion", "content": "what you learned about the user", "confidence": 0.65}
          ]
        }

        Rules:
        - corrections array can be empty if the sentence is perfect
        - new_vocabulary should be words from YOUR reply that the learner might not know
        - memory_facts confidence ranges from 0.3 (guess) to 0.9 (certain)
        - Do NOT wrap JSON in markdown code blocks
        """

        let jsonString = try await chatCompletion(
            system: systemPrompt,
            user: "Learner said: \"\(userTranscript)\"",
            jsonMode: true,
            temperature: 0.7
        )

        let llmResponse = try JSONDecoder().decode(LLMChatResponse.self, from: Data(jsonString.utf8))
        return mapToLocal(llmResponse)
    }

    // MARK: - Networking

    private func chatCompletion(
        system: String,
        user: String,
        jsonMode: Bool,
        temperature: Double
    ) async throws -> String {
        let url = URL(string: "\(baseURL)/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30

        let body = ChatCompletionRequest(
            model: model,
            messages: [
                APIMessage(role: "system", content: system),
                APIMessage(role: "user", content: user)
            ],
            temperature: temperature,
            response_format: jsonMode ? .init(type: "json_object") : nil
        )

        request.httpBody = try JSONEncoder().encode(body)

        let (data, httpResponse) = try await URLSession.shared.data(for: request)

        guard let http = httpResponse as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let http = httpResponse as? HTTPURLResponse
            throw LiveServiceError.apiError(statusCode: http?.statusCode ?? -1)
        }

        let completion = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)

        guard let content = completion.choices.first?.message.content else {
            throw LiveServiceError.emptyResponse
        }

        return content
    }

    // MARK: - DTO → Domain mapping

    private func mapToLocal(_ llm: LLMChatResponse) -> ChatResponse {
        let now = Date.now

        let corrections = llm.corrections.map { c in
            EnglishCorrection(
                original: c.original,
                corrected: c.corrected,
                type: EnglishCorrectionType(rawValue: c.type) ?? .grammar,
                explanation: c.explanation,
                createdAt: now,
                reviewCount: 0,
                nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: now)
            )
        }

        let vocabulary = llm.new_vocabulary.map { v in
            VocabularyEntry(
                word: v.word,
                phonetic: v.phonetic,
                definitionEN: v.definition_en,
                definitionZH: v.definition_zh,
                contextSentence: v.context_sentence,
                masteryLevel: 0,
                nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: now),
                createdAt: now
            )
        }

        let memories = llm.memory_facts.compactMap { m -> MemoryFact? in
            guard let category = MemoryCategory(rawValue: m.category) else { return nil }
            return MemoryFact(
                category: category,
                content: m.content,
                confidence: m.confidence,
                createdAt: now,
                lastReferencedAt: now
            )
        }

        return ChatResponse(
            reply: llm.reply,
            corrections: corrections,
            newVocabulary: vocabulary,
            memoryFacts: memories
        )
    }
}

// MARK: - Errors

enum LiveServiceError: LocalizedError {
    case apiError(statusCode: Int)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .apiError(let code): return "API returned status \(code)"
        case .emptyResponse: return "No content in API response"
        }
    }
}
