import SwiftUI

struct RootShellView: View {
    @EnvironmentObject private var appModel: AriaAppModel

    var body: some View {
        NavigationStack {
            ZStack {
                AriaTheme.canvas
                    .ignoresSafeArea()

                AriaTheme.glow
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                currentScreen
            }
            .preferredColorScheme(.light)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                RootNavigationBar()
                    .environmentObject(appModel)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
            }
        }
    }

    @ViewBuilder
    private var currentScreen: some View {
        switch appModel.selectedSection {
        case .journal:
            LearningJournalScreen()
        case .conversation:
            ConversationScreen()
        case .memory:
            MemoryArchiveScreen()
        }
    }
}

private struct RootNavigationBar: View {
    @EnvironmentObject private var appModel: AriaAppModel

    var body: some View {
        let isImmersive = appModel.selectedSection == .conversation && appModel.isActiveSession

        HStack(spacing: 14) {
            NavigationGlyphButton(
                title: AppSection.journal.title,
                systemImage: AppSection.journal.systemImage,
                isSelected: appModel.selectedSection == .journal,
                chromeOpacity: isImmersive ? 0.62 : 1.0
            ) {
                appModel.select(section: .journal)
            }

            Spacer(minLength: 0)

            Button(action: appModel.triggerPrimaryAction) {
                ZStack {
                    Circle()
                        .fill(AriaTheme.ink)
                        .frame(width: 68, height: 68)
                        .overlay {
                            Circle()
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                        }
                        .shadow(color: AriaTheme.ink.opacity(0.18), radius: 16, x: 0, y: 10)

                    Circle()
                        .stroke(appModel.isProcessing ? AriaTheme.blue.opacity(0.22) : AriaTheme.hairline, lineWidth: 9)
                        .frame(width: 86, height: 86)
                        .scaleEffect(appModel.isProcessing ? 1.06 : 0.94)
                        .opacity(appModel.isProcessing ? 1.0 : 0.42)

                    Image(systemName: iconName)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.white)
                        .symbolEffect(.pulse.byLayer, isActive: appModel.isProcessing)
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            NavigationGlyphButton(
                title: AppSection.memory.title,
                systemImage: AppSection.memory.systemImage,
                isSelected: appModel.selectedSection == .memory,
                chromeOpacity: isImmersive ? 0.62 : 1.0
            ) {
                appModel.select(section: .memory)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(isImmersive ? .ultraThinMaterial : .thinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(isImmersive ? 0.04 : 0.08), radius: 20, x: 0, y: 10)
        .animation(.snappy(duration: 0.28), value: appModel.isProcessing)
        .animation(.easeInOut(duration: 0.28), value: isImmersive)
    }

    private var iconName: String {
        switch appModel.status {
        case .idle:
            return "mic.fill"
        case .listening:
            return "waveform"
        case .thinking:
            return "ellipsis"
        case .speaking:
            return "speaker.wave.2.fill"
        case .wrappingUp:
            return "hand.wave.fill"
        }
    }
}

private struct NavigationGlyphButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let chromeOpacity: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(isSelected ? AriaTheme.ink.opacity(chromeOpacity) : AriaTheme.slate.opacity(0.58 * chromeOpacity))

                Text(title.uppercased())
                    .font(.system(size: 9, weight: .medium))
                    .tracking(1.8)
                    .foregroundStyle(isSelected ? AriaTheme.ink.opacity(chromeOpacity) : AriaTheme.slate.opacity(0.45 * chromeOpacity))
            }
            .frame(width: 72, height: 54)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .opacity(chromeOpacity)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
