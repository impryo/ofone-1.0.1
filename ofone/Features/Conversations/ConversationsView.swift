import SwiftUI
import Combine

struct ConversationsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var vm = ConversationsViewModel()
    @State private var selectedConversation: Conversation?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.mtBackground.ignoresSafeArea()

                if vm.conversations.isEmpty {
                    emptyState
                } else {
                    conversationList
                }
            }
            .navigationTitle("Чаты")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    btStatusBadge
                }
            }
            .navigationDestination(item: $selectedConversation) { conv in
                if let contact = vm.contact(for: conv) {
                    ChatView(conversation: conv, contact: contact)
                }
            }
            .onAppear { vm.setup(appState: appState) }
        }
    }

    // MARK: - List
    private var conversationList: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(vm.conversations) { conv in
                    if let contact = vm.contact(for: conv) {
                        ConversationRow(conversation: conv, contact: contact)
                            .onTapGesture { selectedConversation = conv }
                    }
                }
            }
            .padding(.horizontal, MT.md)
            .padding(.top, MT.sm)
        }
    }

    // MARK: - Empty
    private var emptyState: some View {
        VStack(spacing: MT.md) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 48))
                .foregroundColor(.mtTextSecondary)
            Text("Нет активных чатов")
                .font(.mtHeadline).foregroundColor(.mtTextPrimary)
            Text("Добавь контакт во вкладке «Контакты»\nили жди пока кто-то окажется рядом")
                .font(.mtBody).foregroundColor(.mtTextSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    // MARK: - BT Status
    private var btStatusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(vm.isConnected ? Color.mtGreen : Color.mtTextSecondary)
                .frame(width: 7, height: 7)
            Text(vm.peerCountText)
                .font(.mtSmall)
                .foregroundColor(.mtTextSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.mtSurface2)
        .cornerRadius(20)
    }
}

// MARK: - ConversationRow
struct ConversationRow: View {
    let conversation: Conversation
    let contact: Contact

    var body: some View {
        HStack(spacing: MT.md) {
            // Avatar
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Circle().fill(Color.mtSurface2).frame(width: 50, height: 50)
                    Text(contact.avatarEmoji).font(.system(size: 24))
                }
                if contact.isNearby {
                    Circle()
                        .fill(Color.mtGreen)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(Color.mtBackground, lineWidth: 2))
                }
            }

            // Content
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(contact.displayName)
                        .font(.mtHeadline)
                        .foregroundColor(.mtTextPrimary)
                    Spacer()
                    Text(conversation.updatedAt.shortTime)
                        .font(.mtSmall)
                        .foregroundColor(.mtTextSecondary)
                }

                HStack {
                    Text(conversation.lastMessage?.content.previewText ?? "Начни переписку")
                        .font(.mtBody)
                        .foregroundColor(.mtTextSecondary)
                        .lineLimit(1)
                    Spacer()
                    if conversation.unreadCount > 0 {
                        Text("\(conversation.unreadCount)")
                            .font(.mtSmall)
                            .foregroundColor(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.mtAccent)
                            .cornerRadius(10)
                    }
                }
            }
        }
        .padding(MT.md)
        .background(Color.mtSurface)
        .cornerRadius(MT.cornerMd)
    }
}

// MARK: - ViewModel
final class ConversationsViewModel: ObservableObject {
    @Published var conversations: [Conversation] = []
    @Published var isConnected = false
    @Published var peerCountText = "не в сети"

    private var appState: AppState?
    private var cancellables = Set<AnyCancellable>()

    func setup(appState: AppState) {
        self.appState = appState
        load()

        appState.bluetoothService.$connectionState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                switch state {
                case .connected(let n):
                    self?.isConnected = true
                    self?.peerCountText = "\(n) рядом"
                default:
                    self?.isConnected = false
                    self?.peerCountText = "поиск..."
                }
            }
            .store(in: &cancellables)

        appState.meshRouter.incomingMessage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.load() }
            .store(in: &cancellables)
    }

    func contact(for conversation: Conversation) -> Contact? {
        appState?.storageService.loadContact(id: conversation.contactID)
    }

    private func load() {
        conversations = appState?.storageService.loadConversations() ?? []
    }
}

// MARK: - Date helper
private extension Date {
    var shortTime: String {
        let cal = Calendar.current
        if cal.isDateInToday(self) {
            return formatted(date: .omitted, time: .shortened)
        } else {
            return formatted(.dateTime.day().month())
        }
    }
}
