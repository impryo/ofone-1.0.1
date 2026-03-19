import Foundation

/// Локальное хранилище данных.
/// MVP: UserDefaults + JSON.
/// Продакшн: заменить на SQLCipher для полного шифрования БД.
final class StorageService {

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    // MARK: - LocalUser

    func saveLocalUser(_ user: LocalUser) {
        save(user, key: "localUser")
    }

    func loadLocalUser() -> LocalUser? {
        load(LocalUser.self, key: "localUser")
    }

    // MARK: - Contacts

    func saveContact(_ contact: Contact) {
        var contacts = loadContacts()
        contacts.removeAll { $0.id == contact.id }
        contacts.append(contact)
        save(contacts, key: "contacts")
    }

    func loadContacts() -> [Contact] {
        load([Contact].self, key: "contacts") ?? []
    }

    func loadContact(id: UUID) -> Contact? {
        loadContacts().first { $0.id == id }
    }

    func deleteContact(id: UUID) {
        var contacts = loadContacts()
        contacts.removeAll { $0.id == id }
        save(contacts, key: "contacts")
    }

    // MARK: - Conversations

    func saveConversation(_ conversation: Conversation) {
        var all = loadConversations()
        all.removeAll { $0.id == conversation.id }
        all.append(conversation)
        all.sort { $0.updatedAt > $1.updatedAt }
        save(all, key: "conversations")
    }

    func loadConversations() -> [Conversation] {
        load([Conversation].self, key: "conversations") ?? []
    }

    // MARK: - Messages

    func saveMessage(_ message: Message) {
        var messages = loadMessages(conversationID: message.conversationID)
        messages.removeAll { $0.id == message.id }
        messages.append(message)
        messages.sort { $0.sentAt < $1.sentAt }
        save(messages, key: "messages_\(message.conversationID)")
    }

    func loadMessages(conversationID: UUID) -> [Message] {
        load([Message].self, key: "messages_\(conversationID)") ?? []
    }

    // MARK: - Generic helpers

    private func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? encoder.encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    // MARK: - Clear all (for tests / logout)

    func clearAll() {
        let domain = Bundle.main.bundleIdentifier ?? "com.meshtalk"
        UserDefaults.standard.removePersistentDomain(forName: domain)
    }
}
