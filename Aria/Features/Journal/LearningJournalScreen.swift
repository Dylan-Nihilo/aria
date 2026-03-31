import SwiftUI

struct LearningJournalScreen: View {
    @EnvironmentObject private var appModel: AriaAppModel

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 26) {
                header
                stats
                correctionsSection
                vocabularySection
                reviewButton
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 130)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Learning Journal")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(AriaTheme.ink)

            Text("Daily corrections, vocabulary growth, and spaced repetition signals.")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(AriaTheme.slate)
        }
    }

    private var stats: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            StatCard(value: "\(appModel.journalStats.correctionsCount)", label: "Corrections")
            StatCard(value: "\(appModel.journalStats.newVocabularyCount)", label: "New Words")
            StatCard(value: "\(appModel.journalStats.accuracy)%", label: "Accuracy")
        }
    }

    private var correctionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Corrections")

            ForEach(appModel.corrections) { correction in
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(correction.type.label.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(2)
                            .foregroundStyle(tagColor(for: correction.type))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(tagColor(for: correction.type).opacity(0.1))
                            .clipShape(Capsule())

                        Spacer()

                        Text(correction.nextReviewAt.formatted(.dateTime.month().day()))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AriaTheme.mist)
                    }

                    HStack(spacing: 8) {
                        Text(correction.original)
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(AriaTheme.red)
                            .strikethrough()

                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AriaTheme.mist)

                        Text(correction.corrected)
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(AriaTheme.ink)
                    }

                    Text(correction.explanation)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AriaTheme.slate)
                }
                .ariaCard()
            }
        }
    }

    private var vocabularySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("New Vocabulary")

            ForEach(appModel.vocabulary) { entry in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(entry.word)
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(AriaTheme.ink)

                        Spacer()

                        Text(entry.phonetic)
                            .font(.system(.body, design: .monospaced, weight: .regular))
                            .foregroundStyle(AriaTheme.slate)
                    }

                    Text(entry.definitionEN)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(AriaTheme.ink)

                    Text(entry.definitionZH)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AriaTheme.mist)

                    Text(entry.contextSentence)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(AriaTheme.slate)

                    HStack {
                        masteryDots(level: entry.masteryLevel)
                        Spacer()
                        Text(entry.nextReviewAt.formatted(.dateTime.month().day()))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AriaTheme.mist)
                    }
                }
                .ariaCard()
            }
        }
    }

    private var reviewButton: some View {
        Button(action: appModel.triggerPrimaryAction) {
            Text("Start Review Session")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(AriaTheme.ink)
                )
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .medium))
            .tracking(2.6)
            .foregroundStyle(AriaTheme.mist)
    }

    private func tagColor(for type: EnglishCorrectionType) -> Color {
        switch type {
        case .grammar:
            return AriaTheme.blue
        case .vocabulary:
            return AriaTheme.green
        case .pronunciation:
            return AriaTheme.orange
        }
    }

    private func masteryDots(level: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<5, id: \.self) { index in
                Circle()
                    .fill(index <= level ? AriaTheme.ink : AriaTheme.cloud)
                    .frame(width: 6, height: 6)
            }
        }
    }
}

private struct StatCard: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 10) {
            Text(value)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(AriaTheme.ink)

            Text(label.uppercased())
                .font(.system(size: 10, weight: .medium))
                .tracking(2.1)
                .foregroundStyle(AriaTheme.mist)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }
}
