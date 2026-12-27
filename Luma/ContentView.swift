import SwiftUI

struct ContentView: View {
    struct Message: Identifiable, Sendable {
        enum Role: String, Sendable { case user, assistant }
        let id = UUID()
        let role: Role
        let text: String
    }

    typealias Reply = @Sendable ([Message]) async throws -> String

    private let reply: Reply?
    @State private var messages: [Message] = []
    @State private var draft = ""
    @State private var pending: Task<Void, Never>?
    @State private var errorMessage: String?
    @FocusState private var composerFocused: Bool

    init(reply: Reply? = nil) {
        self.reply = reply
    }

    private let background = Color(red: 0.071, green: 0.067, blue: 0.118)
    private let panel = Color(red: 0.115, green: 0.096, blue: 0.175)
    private let border = Color(red: 0.27, green: 0.22, blue: 0.36)
    private let lavender = Color(red: 0.70, green: 0.60, blue: 1)
    private let secondary = Color(red: 0.76, green: 0.72, blue: 0.82)
    private let ink = Color(red: 0.10, green: 0.06, blue: 0.19)

    private struct Starter: Identifiable {
        var id: String { title }
        let title: String
        let icon: String
        let tint: Color
        let prompt: String
        let sample: String
    }

    private var starters: [Starter] {
        [
            .init(title: "Brainstorm ideas", icon: "lightbulb", tint: lavender,
                  prompt: "Give me three creative weekend project ideas.",
                  sample: "Here are three weekend projects you can finish in a day:\n\n1. Make a photo zine using pictures from a single walk.\n2. Create a tiny recipe site for your three favorite meals.\n3. Build a one-screen iPhone app that suggests something fun to do nearby."),
            .init(title: "Help me write", icon: "pencil", tint: Color(red: 0.96, green: 0.68, blue: 0.73),
                  prompt: "Write a short, warm thank-you message.",
                  sample: "Thank you for showing up for me. Your kindness made a real difference, and I’m grateful you took the time. I hope I can return the favor soon."),
            .init(title: "Learn something", icon: "book", tint: Color(red: 0.65, green: 0.85, blue: 1),
                  prompt: "Explain why the sky is blue in simple terms.",
                  sample: "Sunlight looks white, but it contains many colors. As it passes through the atmosphere, tiny molecules scatter blue light more than red light. That scattered blue light reaches your eyes from all directions, making the whole sky look blue."),
            .init(title: "Make a plan", icon: "checklist", tint: Color(red: 0.62, green: 0.89, blue: 0.78),
                  prompt: "Help me plan a relaxing Sunday.",
                  sample: "Start with a slow breakfast and a walk. Pick one small thing you’d like to get done, then leave the afternoon open for a book, a nap, or time with a friend. Cap the evening with an easy dinner and put your phone away a little early.")
        ]
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                header
                GeometryReader { content in
                    ScrollViewReader { scroll in
                        ScrollView {
                            if messages.isEmpty {
                                welcome
                                    .frame(minHeight: content.size.height)
                            } else {
                                transcript
                            }
                        }
                        .defaultScrollAnchor(messages.isEmpty ? .top : .bottom)
                        .scrollDismissesKeyboard(.interactively)
                        .onChange(of: messages.count) { _, _ in scroll.scrollTo("latest", anchor: .bottom) }
                        .onChange(of: pending != nil) { _, _ in scroll.scrollTo("latest", anchor: .bottom) }
                        .onChange(of: composerFocused) { _, isFocused in
                            if isFocused && !messages.isEmpty {
                                scroll.scrollTo("latest", anchor: .bottom)
                            }
                        }
                    }
                }
                composer
            }
            .frame(maxWidth: 640)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .tint(lavender)
        .onDisappear { pending?.cancel(); pending = nil }
    }

    private var header: some View {
        HStack(spacing: 11) {
            avatar(size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text("Luma").font(.headline).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            Button(action: reset) {
                Label("New chat", systemImage: "square.and.pencil")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(lavender)
                    .padding(.horizontal, 8)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(panel.opacity(0.55))
        .overlay(alignment: .bottom) { Rectangle().fill(border).frame(height: 1) }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var welcome: some View {
        VStack(spacing: 12) {
            orb
            Text("YOUR AI COMPANION")
                .font(.subheadline.weight(.semibold)).tracking(2.5)
                .foregroundStyle(lavender)
            Text("What’s on your mind?")
                .font(.largeTitle.weight(.semibold)).tracking(-1.4)
                .accessibilityAddTraits(.isHeader)
            Text("Ask a question, explore an idea, or just say hello.")
                .font(.body).foregroundStyle(secondary)
                .frame(maxWidth: 315)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8),
                                     count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 8) {
                ForEach(starters) { item in
                    Button { send(item.prompt) } label: {
                        Label {
                            Text(item.title).foregroundStyle(.white)
                        } icon: {
                            Image(systemName: item.icon).foregroundStyle(item.tint)
                        }
                        .font(.subheadline.weight(.medium))
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .background(panel, in: .rect(cornerRadius: 13))
                        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(border) }
                        .contentShape(.rect(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(item.prompt)
                }
            }
            .frame(maxWidth: 450)
            .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
    }

    private var orb: some View {
        ZStack {
            Ellipse().fill(RadialGradient(colors: [lavender.opacity(0.43), .clear],
                                          center: .center, startRadius: 12, endRadius: 106))
                .frame(width: 220, height: 148)
            Ellipse().stroke(lavender.opacity(0.40), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
                .frame(width: 176, height: 68).rotationEffect(.degrees(17))
            Ellipse().stroke(lavender.opacity(0.54), lineWidth: 1)
                .frame(width: 160, height: 48).rotationEffect(.degrees(-19))
            Circle()
                .fill(RadialGradient(colors: [lavender, Color(red: 0.29, green: 0.19, blue: 0.68), ink],
                                     center: .topLeading, startRadius: 5, endRadius: 100))
                .overlay { Circle().strokeBorder(lavender.opacity(0.6)) }
                .frame(width: 88, height: 88)
            Ellipse().trim(from: 0.0, to: 0.46).stroke(lavender.opacity(0.55), lineWidth: 1)
                .frame(width: 160, height: 48).rotationEffect(.degrees(-19))
            Image(systemName: "sparkle").font(.system(size: 49, weight: .regular)).foregroundStyle(.white)
            Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(lavender).offset(x: 31, y: -24)
            Circle().fill(lavender).frame(width: 6, height: 6).offset(x: -71, y: 24)
            Circle().fill(lavender).frame(width: 5, height: 5).offset(x: 73, y: -22)
        }
        .accessibilityHidden(true)
    }

    private func avatar(size: CGFloat) -> some View {
        Image(systemName: "sparkle")
            .font(.system(size: size * 0.54))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(.linearGradient(colors: [Color(red: 0.33, green: 0.24, blue: 0.61), panel],
                                        startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: .rect(cornerRadius: size * 0.31))
            .overlay { RoundedRectangle(cornerRadius: size * 0.31).strokeBorder(lavender.opacity(0.42)) }
            .accessibilityHidden(true)
    }

    private var transcript: some View {
        LazyVStack(spacing: 16) {
            ForEach(messages) { message in
                let fromUser = message.role == .user
                HStack(alignment: .top, spacing: 8) {
                    if fromUser { Spacer(minLength: 37) } else { avatar(size: 32) }
                    Text(message.text)
                        .font(.body)
                        .foregroundStyle(fromUser ? ink : .white)
                        .textSelection(.enabled)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(fromUser ? lavender : panel, in: .rect(cornerRadius: 17))
                        .accessibilityLabel(Text(fromUser ? "You: \(message.text)" : "Luma: \(message.text)"))
                    if !fromUser { Spacer(minLength: 8) }
                }
            }
            if pending != nil {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small).accessibilityHidden(true)
                    Text("Luma is typing…").font(.subheadline).foregroundStyle(secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 40)
            }
            if let errorMessage {
                VStack(alignment: .leading, spacing: 0) {
                    Text(errorMessage).font(.subheadline).foregroundStyle(secondary)
                    Button("Try again") { requestReply() }
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 40)
            }
            Color.clear.frame(height: 1).id("latest").accessibilityHidden(true)
        }
        .padding(16)
    }

    private var composer: some View {
        VStack(spacing: 9) {
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Message Luma…", text: $draft, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...5)
                    .focused($composerFocused)
                    .padding(.leading, 9)
                    .padding(.vertical, 10)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Message Luma")
                Button { send(draft) } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(ink)
                        .frame(width: 44, height: 44)
                        .background(canSend ? lavender : Color(red: 0.52, green: 0.44, blue: 0.69),
                                    in: .rect(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Send message")
                .disabled(!canSend)
            }
            .padding(5)
            .background(panel, in: .rect(cornerRadius: 19))
            .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(composerFocused ? lavender : border) }
            Text(reply == nil ? "Chats aren’t saved" : "Chats aren’t saved on this device")
                .font(.subheadline).foregroundStyle(secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(background)
        .overlay(alignment: .top) { Rectangle().fill(border).frame(height: 1) }
    }

    private var canSend: Bool {
        pending == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, pending == nil else { return }
        messages.append(Message(role: .user, text: text))
        draft = ""
        requestReply()
    }

    private func requestReply() {
        guard pending == nil, let last = messages.last, last.role == .user else { return }
        errorMessage = nil
        let conversation = messages
        let sample = starters.first { $0.prompt == last.text }?.sample
        let provider = reply
        pending = Task { @MainActor in
            do {
                let response: String
                if let provider {
                    response = try await provider(conversation)
                } else {
                    try await Task.sleep(for: .milliseconds(650))
                    response = sample ?? "You’ve reached the demo version of Luma. There’s no AI model connected yet. Try one of the starter prompts for a sample reply."
                }
                try Task.checkCancellation()
                let text = response.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    errorMessage = "Luma returned an empty reply."
                } else {
                    messages.append(Message(role: .assistant, text: text))
                }
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
            if !Task.isCancelled { pending = nil }
        }
    }

    private func reset() {
        pending?.cancel()
        pending = nil
        errorMessage = nil
        messages = []
        draft = ""
        composerFocused = false
    }
}

#Preview {
    ContentView { messages in
        try await OpenRouterService.sendMessage(history: messages)
    }
}
