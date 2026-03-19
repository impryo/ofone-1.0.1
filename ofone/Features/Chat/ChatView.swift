import SwiftUI
import Combine

struct ChatView: View {
    let conversation: Conversation
    let contact: Contact

    @EnvironmentObject var appState: AppState
    @StateObject private var vm = ChatViewModel()
    @State private var inputText = ""
    @FocusState private var inputFocused: Bool

    var body: some View {
        ZStack {
            Color.mtBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                // Шапка с инфо о контакте
                chatHeader

                Divider().background(Color.mtBorder)

                // Список сообщений
                messageList

                Divider().background(Color.mtBorder)

                // Input bar
                inputBar
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(false)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { vm.setup(appState: appState, conversation: conversation, contact: contact) }
    }

    // MARK: - Header
    private var chatHeader: some View {
        HStack(spacing: MT.sm) {
            ZStack {
                Circle().fill(Color.mtSurface2).frame(width: 36, height: 36)
                Text(contact.avatarEmoji).font(.system(size: 18))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(contact.displayName).font(.mtHeadline).foregroundColor(.mtTextPrimary)
                HStack(spacing: 4) {
                    Circle()
                        .fill(contact.isNearby ? Color.mtGreen : Color.mtTextSecondary)
                        .frame(width: 6, height: 6)
                    Text(contact.isNearby ? "рядом · Bluetooth" : "не в зоне")
                        .font(.mtSmall).foregroundColor(.mtTextSecondary)
                }
            }
            Spacer()
            // Lock icon — E2E indicator
            HStack(spacing: 3) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10))
                Text("E2E")
                    .font(.mtSmall)
            }
            .foregroundColor(.mtGreen)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.mtGreen.opacity(0.1))
            .cornerRadius(8)
        }
        .padding(.horizontal, MT.md)
        .padding(.vertical, 10)
        .background(Color.mtBackground)
    }

    // MARK: - Message list
    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(vm.messages) { message in
                        MessageBubble(
                            message: message,
                            isMe: message.senderID == appState.currentUser?.id
                        )
                        .id(message.id)
                    }
                }
                .padding(.horizontal, MT.md)
                .padding(.vertical, MT.sm)
            }
            .onChange(of: vm.messages.count) {
                if let last = vm.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }

    // MARK: - Input bar
    private var inputBar: some View {
        HStack(spacing: MT.sm) {
            TextField("Сообщение...", text: $inputText, axis: .vertical)
                .font(.mtBody)
                .foregroundColor(.mtTextPrimary)
                .lineLimit(1...5)
                .padding(.horizontal, MT.md)
                .padding(.vertical, 10)
                .background(Color.mtSurface2)
                .cornerRadius(MT.cornerLg)
                .focused($inputFocused)

            Button(action: sendMessage) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 36))
                    .foregroundColor(inputText.isEmpty ? .mtTextSecondary : .mtAccent)
            }
            .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .animation(.easeInOut(duration: 0.15), value: inputText.isEmpty)
        }
        .padding(.horizontal, MT.md)
        .padding(.vertical, MT.sm)
        .background(Color.mtBackground)
    }

    private func sendMessage() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        inputText = ""
        vm.send(text: text)
    }
}

// MARK: - MessageBubble
struct MessageBubble: View {
    let message: Message
    let isMe: Bool

    var body: some View {
        HStack {
            if isMe { Spacer(minLength: 60) }

            VStack(alignment: isMe ? .trailing : .leading, spacing: 3) {
                Text(message.content.previewText)
                    .font(.mtBody)
                    .foregroundColor(isMe ? .white : .mtTextPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(isMe ? Color.mtBubbleMe : Color.mtBubbleThem)
                    .cornerRadius(isMe ? 18 : 18, corners: isMe
                        ? [.topLeft, .topRight, .bottomLeft]
                        : [.topLeft, .topRight, .bottomRight]
                    )

                HStack(spacing: 4) {
                    Text(message.sentAt.formatted(date: .omitted, time: .shortened))
                        .font(.mtSmall)
                        .foregroundColor(.mtTextSecondary)

                    if isMe {
                        statusIcon
                    }
                }
                .padding(.horizontal, 4)
            }

            if !isMe { Spacer(minLength: 60) }
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch message.status {
        case .sending:
            Image(systemName: "clock").font(.system(size: 10)).foregroundColor(.mtTextSecondary)
        case .sent:
            Image(systemName: "checkmark").font(.system(size: 10)).foregroundColor(.mtTextSecondary)
        case .delivered:
            Image(systemName: "checkmark.circle.fill").font(.system(size: 10)).foregroundColor(.mtGreen)
        case .failed:
            Image(systemName: "exclamationmark.circle").font(.system(size: 10)).foregroundColor(.red)
        }
    }
}

// MARK: - ChatViewModel
final class ChatViewModel: ObservableObject {
    @Published var messages: [Message] = []

    private var appState: AppState?
    private var conversation: Conversation?
    private var contact: Contact?
    private var cancellables = Set<AnyCancellable>()

    func setup(appState: AppState, conversation: Conversation, contact: Contact) {
        self.appState     = appState
        self.conversation = conversation
        self.contact      = contact
        loadMessages()

        appState.meshRouter.incomingMessage
            .filter { $0.conversationID == conversation.id }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                self?.messages.append(message)
                appState.storageService.saveMessage(message)
            }
            .store(in: &cancellables)
    }

    func send(text: String) {
        guard
            let appState,
            let user = appState.currentUser,
            let contact
        else { return }

        do {
            var message = try appState.meshRouter.sendMessage(.text(text), to: contact, from: user)
            messages.append(message)
            appState.storageService.saveMessage(message)

            // После отправки обновим статус
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                message.status = .sent
                if let idx = self.messages.firstIndex(where: { $0.id == message.id }) {
                    self.messages[idx] = message
                    appState.storageService.saveMessage(message)
                }
            }
        } catch {
            print("[Chat] Send error: \(error)")
        }
    }

    private func loadMessages() {
        guard let conv = conversation else { return }
        messages = appState?.storageService.loadMessages(conversationID: conv.id) ?? []
    }
}

// MARK: - Rounded corners helper
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCornerShape(radius: radius, corners: corners))
    }
}

struct RoundedCornerShape: Shape {
    var radius: CGFloat
    var corners: UIRectCorner

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}
