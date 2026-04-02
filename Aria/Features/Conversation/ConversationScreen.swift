import SwiftUI

// MARK: - Immersive Chat View (safeAreaInset header)

// MARK: - Main Screen

struct ConversationScreen: View {
    @EnvironmentObject private var appModel: AriaAppModel
    @State private var selectedAnnotationTokenID: String?
    @State private var annotationDismissTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if !appModel.displayMode.isActive {
                    IdleHeroView(proxy: proxy, status: appModel.status)
                        .transition(.opacity)
                }

                if appModel.displayMode.isActive {
                    ImmersiveChatView(
                        proxy: proxy,
                        appModel: appModel,
                        selectedAnnotationTokenID: $selectedAnnotationTokenID,
                        onAnnotationTap: presentAnnotation
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.88), value: appModel.displayMode.isActive)
            .onChange(of: appModel.displayMode) { _, _ in
                clearAnnotation()
            }
            .onDisappear {
                annotationDismissTask?.cancel()
            }
        }
    }

    // MARK: - Annotation

    private func presentAnnotation(_ token: RenderableToken) {
        guard token.style == .annotatable else { return }

        annotationDismissTask?.cancel()

        withAnimation(.easeOut(duration: 0.18)) {
            selectedAnnotationTokenID = token.id
        }

        annotationDismissTask = Task {
            try? await Task.sleep(for: .milliseconds(1800))
            if Task.isCancelled { return }

            await MainActor.run {
                if selectedAnnotationTokenID == token.id {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedAnnotationTokenID = nil
                    }
                }
            }
        }
    }

    private func clearAnnotation() {
        annotationDismissTask?.cancel()
        annotationDismissTask = nil
        guard selectedAnnotationTokenID != nil else { return }

        withAnimation(.easeInOut(duration: 0.18)) {
            selectedAnnotationTokenID = nil
        }
    }
}

// MARK: - Idle Hero View

private struct IdleHeroView: View {
    @EnvironmentObject private var appModel: AriaAppModel
    let proxy: GeometryProxy
    let status: AriaStatus

    private var hasTopics: Bool { !appModel.dailyTopics.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            // Header — always visible, tighter top when topics shown
            IdleHeader()
                .padding(.horizontal, 24)
                .padding(.top, hasTopics ? 8 : 16)

            Spacer(minLength: hasTopics ? 4 : max(proxy.size.height * 0.04, 16))

            // Portrait — slightly smaller when topics need space
            PortraitCluster(
                status: status,
                diameter: min(proxy.size.width * (hasTopics ? 0.6 : 0.78), hasTopics ? 244 : 324),
                particleWidth: min(proxy.size.width * (hasTopics ? 0.54 : 0.7), hasTopics ? 208 : 258),
                particleHeight: min(proxy.size.width * (hasTopics ? 0.6 : 0.78), hasTopics ? 232 : 290),
                opacity: 1.0
            )

            Spacer().frame(height: hasTopics ? 14 : 24)

            Text("ARIA")
                .font(.system(size: 21, weight: .semibold))
                .tracking(8)
                .foregroundStyle(AriaTheme.ink)

            Spacer().frame(height: hasTopics ? 8 : 16)

            StatusPill(status: status)

            Spacer(minLength: hasTopics ? 14 : 0)

            // Topic chips
            if hasTopics {
                TopicList(topics: appModel.dailyTopics) { topic in
                    appModel.selectTopic(topic)
                }
                .padding(.horizontal, 28)
            } else {
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 126)
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: hasTopics)
    }
}

// MARK: - Topic List

private struct TopicList: View {
    let topics: [ConversationTopic]
    let onSelect: (ConversationTopic) -> Void
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(topics.prefix(4).enumerated()), id: \.element.id) { index, topic in
                TopicChip(topic: topic) {
                    onSelect(topic)
                }
                .offset(y: appeared ? 0 : 24)
                .opacity(appeared ? 1 : 0)
                .animation(
                    .spring(response: 0.4, dampingFraction: 0.82).delay(Double(index) * 0.06),
                    value: appeared
                )
            }
        }
        .onAppear { appeared = true }
    }
}

private struct TopicChip: View {
    let topic: ConversationTopic
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(topic.emoji)
                    .font(.system(size: 20))

                Text(topic.titleEN)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AriaTheme.ink)

                Text(topic.titleZH)
                    .font(.system(size: 12))
                    .foregroundStyle(AriaTheme.mist)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AriaTheme.slate.opacity(0.4))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.03), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

private struct IdleHeader: View {
    @EnvironmentObject private var appModel: AriaAppModel

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    Text(context.date.formatted(.dateTime.hour().minute()))
                        .font(.system(size: 31, weight: .thin))
                        .foregroundStyle(AriaTheme.ink)
                }

                Text("AI VOICE COMPANION")
                    .font(.system(size: 10, weight: .medium))
                    .tracking(2.8)
                    .foregroundStyle(AriaTheme.mist)
            }

            Spacer()

            HStack(spacing: 8) {
                Circle()
                    .fill(appModel.isConnected ? AriaTheme.blue : AriaTheme.red)
                    .frame(width: 8, height: 8)

                Text(appModel.isConnected ? "Connected" : "Offline")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AriaTheme.slate)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }
}

// MARK: - Immersive Chat View

private struct ImmersiveChatView: View {
    let proxy: GeometryProxy
    @ObservedObject var appModel: AriaAppModel
    @Binding var selectedAnnotationTokenID: String?
    let onAnnotationTap: (RenderableToken) -> Void

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    // Status pill at top of chat
                    StatusPill(status: appModel.status)
                        .padding(.bottom, 20)

                    // Messages
                    ForEach(appModel.allChatMessages) { message in
                        ChatMessageRow(
                            message: message,
                            maxWidth: proxy.size.width,
                            selectedAnnotationTokenID: $selectedAnnotationTokenID,
                            onAnnotationTap: onAnnotationTap
                        )
                        .id(message.id)
                    }

                    // Scroll anchor
                    Color.clear
                        .frame(height: 1)
                        .id("chat-bottom")
                }
                .padding(.bottom, 130)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    ChatHeader(isConnected: appModel.isConnected) {
                        appModel.endSession()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay {
                        Capsule()
                            .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.06), radius: 16, x: 0, y: 8)
                    .padding(.horizontal, 24)
                    .padding(.top, 4)
                    .padding(.bottom, 4)

                    LinearGradient(
                        colors: [Color(red: 0.97, green: 0.98, blue: 1.0), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 16)
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: appModel.allChatMessages.count) { _, _ in
                scrollToBottom(scrollProxy)
            }
            .onChange(of: appModel.displayedUserTranscript) { _, _ in
                scrollToBottom(scrollProxy)
            }
            .onChange(of: appModel.displayedReply) { _, _ in
                scrollToBottom(scrollProxy)
            }
            .onAppear {
                scrollToBottom(scrollProxy, animated: false)
            }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool = true) {
        if animated {
            withAnimation(.easeOut(duration: 0.28)) {
                proxy.scrollTo("chat-bottom", anchor: .bottom)
            }
        } else {
            proxy.scrollTo("chat-bottom", anchor: .bottom)
        }
    }
}

private struct ChatHeader: View {
    let isConnected: Bool
    var onDismiss: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            // Back chevron — tap to return to home
            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AriaTheme.slate)
                }
                .buttonStyle(.plain)
            }

            // Avatar
            Image("AriaAvatar")
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .strokeBorder(.white.opacity(0.3), lineWidth: 0.5)
                }

            Text("ARIA")
                .font(.system(size: 14, weight: .semibold))
                .tracking(3)
                .foregroundStyle(AriaTheme.ink)

            Spacer()

            // Connection indicator — minimal dot only
            Circle()
                .fill(isConnected ? AriaTheme.green : AriaTheme.red)
                .frame(width: 7, height: 7)
        }
    }
}

// MARK: - Shared Components

private struct PortraitCluster: View {
    let status: AriaStatus
    let diameter: CGFloat
    let particleWidth: CGFloat
    let particleHeight: CGFloat
    let opacity: Double

    var body: some View {
        ZStack {
            Circle()
                .fill(AriaTheme.ambientWash)
                .frame(width: diameter, height: diameter)
                .blur(radius: 10)

            ParticlePortraitView(status: status)
                .frame(width: particleWidth, height: particleHeight)
                .opacity(opacity)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct StatusPill: View {
    let status: AriaStatus

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: glyph)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)

            Text(status.title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(2.6)
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(tint.opacity(0.08), in: Capsule())
    }

    private var glyph: String {
        switch status {
        case .idle: "mic"
        case .listening: "waveform"
        case .thinking: "sparkles"
        case .speaking: "speaker.wave.2"
        case .wrappingUp: "hand.wave"
        }
    }

    private var tint: Color {
        switch status {
        case .idle: AriaTheme.slate
        case .listening: AriaTheme.blue
        case .thinking: AriaTheme.purple
        case .speaking: AriaTheme.green
        case .wrappingUp: AriaTheme.orange
        }
    }
}

// MARK: - Chat Message Row

private struct ChatMessageRow: View {
    let message: RenderableMessage
    let maxWidth: CGFloat
    @Binding var selectedAnnotationTokenID: String?
    let onAnnotationTap: (RenderableToken) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if message.speaker == .user {
                Spacer(minLength: maxWidth * 0.18)
            }

            messageContent

            if message.speaker == .assistant {
                Spacer(minLength: maxWidth * 0.1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, message.speaker == .user ? 10 : 14)
    }

    @ViewBuilder
    private var messageContent: some View {
        switch message.speaker {
        case .user:
            userContent
        case .assistant:
            assistantContent
        }
    }

    private var userContent: some View {
        HStack(alignment: .top, spacing: 12) {
            FlowLayout(spacing: 5, lineSpacing: 8) {
                ForEach(message.tokens) { token in
                    UserTokenView(token: token)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            RoundedRectangle(cornerRadius: 1.5)
                .fill(AriaTheme.blue.opacity(0.5))
                .frame(width: 2.5)
                .frame(minHeight: 20)
        }
    }

    private var assistantContent: some View {
        FlowLayout(spacing: 6, lineSpacing: 12) {
            ForEach(message.tokens) { token in
                AssistantTokenView(
                    token: token,
                    isSelected: selectedAnnotationTokenID == token.id
                ) {
                    onAnnotationTap(token)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Token Views

private struct AssistantTokenView: View {
    let token: RenderableToken
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Group {
            switch token.style {
            case .annotatable:
                Button(action: onTap) {
                    ZStack(alignment: .topLeading) {
                        if isSelected, let note = token.note {
                            AnnotationBubble(text: note)
                                .offset(y: -30)
                                .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        }

                        Text(token.text)
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(AriaTheme.ink)
                            .underline(true, pattern: .dash, color: AriaTheme.mist.opacity(0.6))
                    }
                }
                .buttonStyle(.plain)
            default:
                Text(token.text)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(AriaTheme.ink)
            }
        }
    }
}

private struct UserTokenView: View {
    let token: RenderableToken

    var body: some View {
        switch token.style {
        case .corrected:
            HStack(spacing: 4) {
                Text(token.text)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(AriaTheme.mist.opacity(0.8))
                    .strikethrough()

                Text("\u{2192}")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AriaTheme.mist.opacity(0.8))

                Text(token.correctedText ?? "")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AriaTheme.ink.opacity(0.9))
            }
        default:
            Text(token.text)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(AriaTheme.slate)
        }
    }
}

private struct AnnotationBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(AriaTheme.ink.opacity(0.78))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 6)
    }
}
