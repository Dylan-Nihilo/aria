import SwiftUI

struct ConversationScreen: View {
    @EnvironmentObject private var appModel: AriaAppModel
    @State private var selectedAnnotationTokenID: String?
    @State private var annotationDismissTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                // Main content
                switch appModel.displayMode {
                case .idle:
                    idleStage(proxy: proxy)
                default:
                    chatStage(proxy: proxy)
                }

                // Floating header
                header
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .opacity(appModel.isImmersiveConversation ? 0.48 : 1.0)
            }
            .animation(.easeInOut(duration: 0.32), value: appModel.displayMode)
            .onChange(of: appModel.displayMode) { _, _ in
                clearAnnotation()
            }
            .onDisappear {
                annotationDismissTask?.cancel()
            }
        }
    }

    // MARK: - Header

    private var header: some View {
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

    // MARK: - Idle Stage

    private func idleStage(proxy: GeometryProxy) -> some View {
        VStack(spacing: 22) {
            Spacer(minLength: max(proxy.size.height * 0.08, 28))

            portraitCluster(
                diameter: min(proxy.size.width * 0.78, 324),
                particleWidth: min(proxy.size.width * 0.7, 258),
                particleHeight: min(proxy.size.width * 0.78, 290),
                opacity: 1.0
            )

            Text("ARIA")
                .font(.system(size: 21, weight: .semibold))
                .tracking(8)
                .foregroundStyle(AriaTheme.ink)

            statusPill

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 24)
        .padding(.bottom, 126)
    }

    // MARK: - Chat Stage

    private func chatStage(proxy: GeometryProxy) -> some View {
        ScrollViewReader { scrollProxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    // Portrait header
                    chatPortraitHeader(proxy: proxy)

                    // Messages
                    ForEach(appModel.allChatMessages) { message in
                        ChatMessageRow(
                            message: message,
                            maxWidth: proxy.size.width,
                            selectedAnnotationTokenID: $selectedAnnotationTokenID,
                            onAnnotationTap: presentAnnotation
                        )
                        .id(message.id)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .move(edge: .bottom)),
                                removal: .opacity
                            )
                        )
                    }
                }
                .padding(.bottom, 140)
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
        guard let lastID = appModel.allChatMessages.last?.id else { return }

        if animated {
            withAnimation(.easeOut(duration: 0.28)) {
                proxy.scrollTo(lastID, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(lastID, anchor: .bottom)
        }
    }

    private func chatPortraitHeader(proxy: GeometryProxy) -> some View {
        VStack(spacing: 14) {
            portraitCluster(
                diameter: min(proxy.size.width * 0.36, 148),
                particleWidth: min(proxy.size.width * 0.3, 118),
                particleHeight: min(proxy.size.width * 0.34, 136),
                opacity: 0.6
            )

            statusPill

            // Thin separator
            Rectangle()
                .fill(AriaTheme.hairline)
                .frame(height: 0.5)
                .padding(.horizontal, 40)
        }
        .padding(.top, 88)
        .padding(.bottom, 24)
    }

    // MARK: - Shared Components

    private func portraitCluster(
        diameter: CGFloat,
        particleWidth: CGFloat,
        particleHeight: CGFloat,
        opacity: Double
    ) -> some View {
        ZStack {
            Circle()
                .fill(AriaTheme.ambientWash)
                .frame(width: diameter, height: diameter)
                .blur(radius: 10)

            ParticlePortraitView(status: appModel.status)
                .frame(width: particleWidth, height: particleHeight)
                .opacity(opacity)
        }
        .frame(maxWidth: .infinity)
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            Image(systemName: statusGlyph)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(statusTint)

            Text(appModel.status.title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(2.6)
                .foregroundStyle(statusTint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(statusTint.opacity(0.08), in: Capsule())
    }

    private var statusGlyph: String {
        switch appModel.status {
        case .idle:
            return "mic"
        case .listening:
            return "waveform"
        case .thinking:
            return "sparkles"
        case .speaking:
            return "speaker.wave.2"
        }
    }

    private var statusTint: Color {
        switch appModel.status {
        case .idle:
            return AriaTheme.slate
        case .listening:
            return AriaTheme.blue
        case .thinking:
            return AriaTheme.purple
        case .speaking:
            return AriaTheme.green
        }
    }

    // MARK: - Annotation

    private func presentAnnotation(_ token: RenderableToken) {
        guard token.style == .annotatable else {
            return
        }

        annotationDismissTask?.cancel()

        withAnimation(.easeOut(duration: 0.18)) {
            selectedAnnotationTokenID = token.id
        }

        annotationDismissTask = Task {
            try? await Task.sleep(for: .milliseconds(1800))

            if Task.isCancelled {
                return
            }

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

        guard selectedAnnotationTokenID != nil else {
            return
        }

        withAnimation(.easeInOut(duration: 0.18)) {
            selectedAnnotationTokenID = nil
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

    // MARK: User message — right-aligned, accent bar

    private var userContent: some View {
        HStack(alignment: .top, spacing: 12) {
            FlowLayout(spacing: 5, lineSpacing: 8) {
                ForEach(message.tokens) { token in
                    UserTokenView(token: token)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            // Accent bar
            RoundedRectangle(cornerRadius: 1.5)
                .fill(AriaTheme.blue.opacity(0.5))
                .frame(width: 2.5)
                .frame(minHeight: 20)
        }
    }

    // MARK: Assistant message — left-aligned, larger text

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
