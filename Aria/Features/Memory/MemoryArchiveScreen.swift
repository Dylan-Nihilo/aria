import SwiftUI

struct MemoryArchiveScreen: View {
    @EnvironmentObject private var appModel: AriaAppModel

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                header
                ForEach(groupedMemories, id: \.category) { group in
                    MemorySection(category: group.category, items: group.items)
                }
                insightCard
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 130)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text("Your Digital Twin")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(AriaTheme.ink)

                Spacer()

                Text("\(appModel.memories.count)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AriaTheme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
            }

            Text("Aria's understanding of your habits, preferences, and recent life signals.")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(AriaTheme.slate)
        }
    }

    private var groupedMemories: [(category: MemoryCategory, items: [MemoryFact])] {
        MemoryCategory.allCases.compactMap { category in
            let items = appModel.memories.filter { $0.category == category }
            guard items.isEmpty == false else { return nil }
            return (category, items)
        }
    }

    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ARIA'S INSIGHT")
                .font(.system(size: 11, weight: .medium))
                .tracking(2.6)
                .foregroundStyle(AriaTheme.mist)

            Text(appModel.memoryInsight)
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(AriaTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .ariaCard(padding: 22)
    }
}

private struct MemorySection: View {
    let category: MemoryCategory
    let items: [MemoryFact]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(category.title, systemImage: iconName)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(accent)

                Spacer()

                Text("\(items.count)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AriaTheme.mist)
            }

            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 12) {
                    Text(item.content)
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(AriaTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        ConfidenceDots(confidence: item.confidence, accent: accent)
                        Spacer()
                        Text(item.createdAt.formatted(.dateTime.month().day()))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AriaTheme.mist)
                    }

                    if category == .habit {
                        HabitBar(progress: item.confidence, tint: accent)
                    }
                }
                .ariaCard()
            }
        }
    }

    private var iconName: String {
        switch category {
        case .preference:
            return "fork.knife"
        case .lifeEvent:
            return "sparkles"
        case .habit:
            return "figure.walk"
        case .relationship:
            return "person.2"
        case .emotion:
            return "face.smiling"
        }
    }

    private var accent: Color {
        switch category {
        case .preference:
            return AriaTheme.orange
        case .lifeEvent:
            return AriaTheme.blue
        case .habit:
            return AriaTheme.green
        case .relationship:
            return AriaTheme.blue
        case .emotion:
            return AriaTheme.purple
        }
    }
}

private struct ConfidenceDots: View {
    let confidence: Double
    let accent: Color

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(fillColor(for: index))
                    .frame(width: 7, height: 7)
            }
        }
    }

    private func fillColor(for index: Int) -> Color {
        let threshold = Double(index + 1) / 3.0
        return confidence >= threshold ? accent : AriaTheme.cloud
    }
}

private struct HabitBar: View {
    let progress: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AriaTheme.cloud)

                Capsule()
                    .fill(tint)
                    .frame(width: proxy.size.width * max(0.12, progress))
            }
        }
        .frame(height: 8)
    }
}
