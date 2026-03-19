import SwiftUI
import Combine

struct ContactsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var vm = ContactsViewModel()

    var body: some View {
        NavigationStack {
            ZStack {
                Color.mtBackground.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: MT.lg) {

                        // MARK: Nearby section
                        if !vm.nearbyContacts.isEmpty {
                            sectionHeader("📡 Рядом сейчас", count: vm.nearbyContacts.count)
                            LazyVStack(spacing: 2) {
                                ForEach(vm.nearbyContacts) { contact in
                                    ContactRow(contact: contact) {
                                        vm.startChat(with: contact, appState: appState)
                                    }
                                }
                            }
                        }

                        // MARK: Saved section
                        sectionHeader("👥 Сохранённые", count: vm.savedContacts.count)
                        if vm.savedContacts.isEmpty {
                            Text("Сохранённых контактов нет.\nПодойди ближе к другому устройству с MeshTalk.")
                                .font(.mtBody)
                                .foregroundColor(.mtTextSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.vertical, MT.lg)
                                .frame(maxWidth: .infinity)
                        } else {
                            LazyVStack(spacing: 2) {
                                ForEach(vm.savedContacts) { contact in
                                    ContactRow(contact: contact) {
                                        vm.startChat(with: contact, appState: appState)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, MT.md)
                    .padding(.top, MT.sm)
                }
            }
            .navigationTitle("Контакты")
            .onAppear { vm.setup(appState: appState) }
        }
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack {
            Text(title)
                .font(.mtHeadline)
                .foregroundColor(.mtTextPrimary)
            Spacer()
            Text("\(count)")
                .font(.mtSmall)
                .foregroundColor(.mtTextSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.mtSurface2)
                .cornerRadius(8)
        }
    }
}

// MARK: - ContactRow
struct ContactRow: View {
    let contact: Contact
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: MT.md) {
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Circle().fill(Color.mtSurface2).frame(width: 46, height: 46)
                    Text(contact.avatarEmoji).font(.system(size: 22))
                }
                if contact.isNearby {
                    Circle().fill(Color.mtGreen).frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(Color.mtBackground, lineWidth: 2))
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(contact.displayName)
                    .font(.mtHeadline).foregroundColor(.mtTextPrimary)
                Text(contact.isNearby ? "В зоне Bluetooth" : "Последний раз \(contact.lastSeen.relativeString)")
                    .font(.mtSmall).foregroundColor(.mtTextSecondary)
            }

            Spacer()

            // Public key fingerprint
            Text(contact.shortID)
                .font(.mtCaption)
                .foregroundColor(.mtTextSecondary)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Color.mtSurface2)
                .cornerRadius(6)

            Button(action: onTap) {
                Image(systemName: "bubble.right.fill")
                    .foregroundColor(.mtAccent)
                    .font(.system(size: 18))
            }
        }
        .padding(MT.md)
        .background(Color.mtSurface)
        .cornerRadius(MT.cornerMd)
    }
}

// MARK: - ViewModel
final class ContactsViewModel: ObservableObject {
    @Published var nearbyContacts: [Contact] = []
    @Published var savedContacts:  [Contact] = []

    private var appState: AppState?
    private var cancellables = Set<AnyCancellable>()

    func setup(appState: AppState) {
        self.appState = appState
        loadSaved()

        appState.bluetoothService.$nearbyPeers
            .receive(on: DispatchQueue.main)
            .sink { [weak self] peers in
                let contacts = Array(peers.values).filter { $0.isNearby }
                self?.nearbyContacts = contacts
                // Автосохраняем новые контакты
                contacts.forEach { appState.storageService.saveContact($0) }
                self?.loadSaved()
            }
            .store(in: &cancellables)
    }

    func startChat(with contact: Contact, appState: AppState) {
        // Создаём или находим существующий диалог
        let conversations = appState.storageService.loadConversations()
        if conversations.first(where: { $0.contactID == contact.id }) == nil {
            let conv = Conversation(
                id: UUID(),
                contactID: contact.id,
                lastMessage: nil,
                unreadCount: 0,
                createdAt: Date(),
                updatedAt: Date()
            )
            appState.storageService.saveConversation(conv)
        }
        appState.activeTab = .conversations
    }

    private func loadSaved() {
        savedContacts = appState?.storageService.loadContacts()
            .sorted { $0.lastSeen > $1.lastSeen } ?? []
    }
}

// MARK: - Date helper
private extension Date {
    var relativeString: String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f.localizedString(for: self, relativeTo: Date())
    }
}
