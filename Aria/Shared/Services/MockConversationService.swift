import Foundation

struct MockConversationService: ConversationService, Sendable {
    let bootstrapTurns: [ConversationTurn]
    private let seededTurns: [ConversationTurn]

    init(reviewScheduler: ReviewScheduler = ReviewScheduler()) {
        self.seededTurns = Self.makeSeedTurns(reviewScheduler: reviewScheduler)
        self.bootstrapTurns = Array(seededTurns.prefix(3))
    }

    func nextTurn(after existingTurnCount: Int) async throws -> ConversationTurn {
        try await Task.sleep(for: .milliseconds(640))
        let safeIndex = min(existingTurnCount, seededTurns.count - 1)
        return seededTurns[safeIndex]
    }

    func fetchDailyTopics() async throws -> [ConversationTopic] {
        try await Task.sleep(for: .milliseconds(280))
        return [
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
        try await Task.sleep(for: .milliseconds(220))

        switch topic.titleEN {
        case "Morning Routines":
            return "Let's start with your morning rhythm. What is the first small thing that tells you the day has truly begun?"
        case "Weekend Plans":
            return "Weekend plans usually reveal what people are really craving. What kind of weekend would feel ideal to you right now?"
        case "Food and Cooking":
            return "Food always gives us rich language to work with. Tell me about a dish you could describe with confidence and appetite."
        case "Travel Dreams":
            return "Travel dreams say a lot about who we are becoming. Which place keeps returning to your mind, and why does it stay there?"
        default:
            return "Pick any angle you like, and we'll turn it into a natural conversation."
        }
    }

    private static func makeSeedTurns(reviewScheduler: ReviewScheduler) -> [ConversationTurn] {
        let calendar = Calendar.current
        let now = Date.now

        func daysAgo(_ days: Int, hour: Int, minute: Int) -> Date {
            let reference = calendar.date(byAdding: .day, value: -days, to: now) ?? now
            return calendar.date(
                bySettingHour: hour,
                minute: minute,
                second: 0,
                of: reference
            ) ?? reference
        }

        let turnOneTime = daysAgo(2, hour: 19, minute: 20)
        let turnTwoTime = daysAgo(1, hour: 8, minute: 15)
        let turnThreeTime = daysAgo(1, hour: 22, minute: 10)
        let turnFourTime = daysAgo(0, hour: 18, minute: 35)
        let turnFiveTime = daysAgo(0, hour: 23, minute: 10)

        return [
            ConversationTurn(
                userTranscript: "I go to a new bakery yesterday and buy strawberry milk cake.",
                response: ChatResponse(
                    reply: "So you went to a new bakery and bought strawberry milk cake. That sounds delicious. Was the glaze light or very sweet?",
                    corrections: [
                        EnglishCorrection(
                            original: "go",
                            corrected: "went",
                            type: .grammar,
                            explanation: "Use the past tense for a completed action.",
                            createdAt: turnOneTime,
                            reviewCount: 1,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 1, from: turnOneTime)
                        ),
                        EnglishCorrection(
                            original: "buy",
                            corrected: "bought",
                            type: .grammar,
                            explanation: "The past tense of buy is bought.",
                            createdAt: turnOneTime,
                            reviewCount: 1,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 1, from: turnOneTime)
                        )
                    ],
                    newVocabulary: [
                        VocabularyEntry(
                            word: "bakery",
                            phonetic: "/ˈbeɪ.kə.ri/",
                            definitionEN: "A shop that sells bread and cakes.",
                            definitionZH: "面包店",
                            contextSentence: "you went to a new bakery",
                            masteryLevel: 1,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnOneTime),
                            createdAt: turnOneTime
                        ),
                        VocabularyEntry(
                            word: "glaze",
                            phonetic: "/ɡleɪz/",
                            definitionEN: "A thin glossy layer on food.",
                            definitionZH: "糖霜",
                            contextSentence: "Was the glaze light or very sweet?",
                            masteryLevel: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnOneTime),
                            createdAt: turnOneTime
                        )
                    ],
                    memoryFacts: [
                        MemoryFact(
                            category: .preference,
                            content: "User likes strawberry milk cake.",
                            confidence: 0.68,
                            createdAt: turnOneTime,
                            lastReferencedAt: turnOneTime
                        ),
                        MemoryFact(
                            category: .preference,
                            content: "User prefers sweet desserts.",
                            confidence: 0.52,
                            createdAt: turnOneTime,
                            lastReferencedAt: turnOneTime
                        )
                    ]
                ),
                timestamp: turnOneTime
            ),
            ConversationTurn(
                userTranscript: "I still goes to the gym every morning, even when I wake up late.",
                response: ChatResponse(
                    reply: "Even when you wake up late, you still go to the gym every morning. That kind of discipline is rare. Does a brisk workout reset your day?",
                    corrections: [
                        EnglishCorrection(
                            original: "goes",
                            corrected: "go",
                            type: .grammar,
                            explanation: "After I, the verb should stay in the base form.",
                            createdAt: turnTwoTime,
                            reviewCount: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnTwoTime)
                        )
                    ],
                    newVocabulary: [
                        VocabularyEntry(
                            word: "discipline",
                            phonetic: "/ˈdɪs.ə.plɪn/",
                            definitionEN: "The habit of doing something consistently and with control.",
                            definitionZH: "自律",
                            contextSentence: "That kind of discipline is rare.",
                            masteryLevel: 2,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 1, from: turnTwoTime),
                            createdAt: turnTwoTime
                        ),
                        VocabularyEntry(
                            word: "brisk",
                            phonetic: "/brɪsk/",
                            definitionEN: "Quick, energetic, and lively.",
                            definitionZH: "轻快的",
                            contextSentence: "Does a brisk workout reset your day?",
                            masteryLevel: 1,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnTwoTime),
                            createdAt: turnTwoTime
                        )
                    ],
                    memoryFacts: [
                        MemoryFact(
                            category: .habit,
                            content: "User goes to the gym in the morning.",
                            confidence: 0.74,
                            createdAt: turnTwoTime,
                            lastReferencedAt: turnTwoTime
                        )
                    ]
                ),
                timestamp: turnTwoTime
            ),
            ConversationTurn(
                userTranscript: "My colleague Tom always complain, so I feel stress in the office.",
                response: ChatResponse(
                    reply: "Tom really does complain a lot, and it makes the office feel stressful. Maybe setting a small boundary will give you some relief.",
                    corrections: [
                        EnglishCorrection(
                            original: "complain",
                            corrected: "complains",
                            type: .grammar,
                            explanation: "Tom is singular, so the verb needs the third-person form.",
                            createdAt: turnThreeTime,
                            reviewCount: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnThreeTime)
                        ),
                        EnglishCorrection(
                            original: "stress",
                            corrected: "stressed",
                            type: .vocabulary,
                            explanation: "Use the adjective stressed to describe how you feel.",
                            createdAt: turnThreeTime,
                            reviewCount: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnThreeTime)
                        )
                    ],
                    newVocabulary: [
                        VocabularyEntry(
                            word: "boundary",
                            phonetic: "/ˈbaʊn.dər.i/",
                            definitionEN: "A limit that protects your time or energy.",
                            definitionZH: "边界",
                            contextSentence: "Maybe setting a small boundary will give you some relief.",
                            masteryLevel: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnThreeTime),
                            createdAt: turnThreeTime
                        ),
                        VocabularyEntry(
                            word: "relief",
                            phonetic: "/rɪˈliːf/",
                            definitionEN: "A feeling of comfort after stress decreases.",
                            definitionZH: "宽慰",
                            contextSentence: "Maybe setting a small boundary will give you some relief.",
                            masteryLevel: 1,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnThreeTime),
                            createdAt: turnThreeTime
                        )
                    ],
                    memoryFacts: [
                        MemoryFact(
                            category: .relationship,
                            content: "User has a colleague named Tom.",
                            confidence: 0.58,
                            createdAt: turnThreeTime,
                            lastReferencedAt: turnThreeTime
                        ),
                        MemoryFact(
                            category: .emotion,
                            content: "Work tension leaves the user feeling stressed.",
                            confidence: 0.62,
                            createdAt: turnThreeTime,
                            lastReferencedAt: turnThreeTime
                        )
                    ]
                ),
                timestamp: turnThreeTime
            ),
            ConversationTurn(
                userTranscript: "I walked along the riverside and found a quiet alley with jazz music.",
                response: ChatResponse(
                    reply: "A quiet alley with jazz drifting through it sounds cinematic. That kind of atmosphere seems to steady you after a long day.",
                    corrections: [],
                    newVocabulary: [
                        VocabularyEntry(
                            word: "cinematic",
                            phonetic: "/ˌsɪn.əˈmæt.ɪk/",
                            definitionEN: "Visually vivid, as if it belongs in a film.",
                            definitionZH: "很有电影感的",
                            contextSentence: "A quiet alley with jazz drifting through it sounds cinematic.",
                            masteryLevel: 1,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnFourTime),
                            createdAt: turnFourTime
                        ),
                        VocabularyEntry(
                            word: "steady",
                            phonetic: "/ˈsted.i/",
                            definitionEN: "To make something calmer or more stable.",
                            definitionZH: "让人平静",
                            contextSentence: "That kind of atmosphere seems to steady you after a long day.",
                            masteryLevel: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnFourTime),
                            createdAt: turnFourTime
                        )
                    ],
                    memoryFacts: [
                        MemoryFact(
                            category: .preference,
                            content: "User likes jazz at night.",
                            confidence: 0.57,
                            createdAt: turnFourTime,
                            lastReferencedAt: turnFourTime
                        ),
                        MemoryFact(
                            category: .lifeEvent,
                            content: "User recently found a quiet alley by the riverside.",
                            confidence: 0.43,
                            createdAt: turnFourTime,
                            lastReferencedAt: turnFourTime
                        ),
                        MemoryFact(
                            category: .emotion,
                            content: "New places help the user feel calm after a long day.",
                            confidence: 0.64,
                            createdAt: turnFourTime,
                            lastReferencedAt: turnFourTime
                        )
                    ]
                ),
                timestamp: turnFourTime
            ),
            ConversationTurn(
                userTranscript: "I wants to speak English more naturally, even if I sleep very late these days.",
                response: ChatResponse(
                    reply: "Even if you have been sleeping late, you still want to speak English more naturally, and that persistence matters. Maybe a short nightly ritual will make your practice feel effortless.",
                    corrections: [
                        EnglishCorrection(
                            original: "wants",
                            corrected: "want",
                            type: .grammar,
                            explanation: "After I, use want instead of wants.",
                            createdAt: turnFiveTime,
                            reviewCount: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnFiveTime)
                        )
                    ],
                    newVocabulary: [
                        VocabularyEntry(
                            word: "persistence",
                            phonetic: "/pəˈsɪs.təns/",
                            definitionEN: "The ability to keep going without giving up.",
                            definitionZH: "坚持",
                            contextSentence: "That persistence matters.",
                            masteryLevel: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnFiveTime),
                            createdAt: turnFiveTime
                        ),
                        VocabularyEntry(
                            word: "ritual",
                            phonetic: "/ˈrɪtʃ.u.əl/",
                            definitionEN: "A repeated action that becomes part of a routine.",
                            definitionZH: "固定习惯",
                            contextSentence: "Maybe a short nightly ritual will make your practice feel effortless.",
                            masteryLevel: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnFiveTime),
                            createdAt: turnFiveTime
                        ),
                        VocabularyEntry(
                            word: "effortless",
                            phonetic: "/ˈef.ət.ləs/",
                            definitionEN: "Seeming easy and natural.",
                            definitionZH: "毫不费力的",
                            contextSentence: "Make your practice feel effortless.",
                            masteryLevel: 0,
                            nextReviewAt: reviewScheduler.nextReviewDate(reviewCount: 0, from: turnFiveTime),
                            createdAt: turnFiveTime
                        )
                    ],
                    memoryFacts: [
                        MemoryFact(
                            category: .habit,
                            content: "User often practices English late at night.",
                            confidence: 0.55,
                            createdAt: turnFiveTime,
                            lastReferencedAt: turnFiveTime
                        ),
                        MemoryFact(
                            category: .preference,
                            content: "User wants more natural spoken English.",
                            confidence: 0.78,
                            createdAt: turnFiveTime,
                            lastReferencedAt: turnFiveTime
                        )
                    ]
                ),
                timestamp: turnFiveTime
            )
        ]
    }
}
