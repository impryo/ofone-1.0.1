import Foundation
import CryptoKit

// MARK: - LocalUser
/// Текущий пользователь устройства. Хранится локально.
struct LocalUser: Codable, Identifiable {
    let id: UUID
    var displayName: String
    var avatarEmoji: String            // простой аватар без сервера
    let publicKeyData: Data            // Ed25519 публичный ключ
    let createdAt: Date

    init(displayName: String, avatarEmoji: String, publicKeyData: Data) {
        self.id = UUID()
        self.displayName = displayName
        self.avatarEmoji = avatarEmoji
        self.publicKeyData = publicKeyData
        self.createdAt = Date()
    }
}

// MARK: - Contact
/// Удалённый контакт, найденный через Bluetooth или добавленный вручную.
struct Contact: Codable, Identifiable, Hashable {
    let id: UUID                       // = peerID из Bluetooth discovery
    var displayName: String
    var avatarEmoji: String
    let publicKeyData: Data
    var lastSeen: Date
    var isNearby: Bool                 // в зоне Bluetooth прямо сейчас
    let addedAt: Date

    var shortID: String {
        id.uuidString.prefix(8).uppercased()
    }
}

// MARK: - Conversation
struct Conversation: Codable, Identifiable {
    let id: UUID
    let contactID: UUID
    var lastMessage: Message?
    var unreadCount: Int
    var createdAt: Date
    var updatedAt: Date
}

// MARK: - Message
struct Message: Codable, Identifiable {
    let id: UUID
    let conversationID: UUID
    let senderID: UUID
    var content: MessageContent
    var status: Status
    let sentAt: Date
    var deliveredAt: Date?

    enum Status: String, Codable {
        case sending      // в очереди
        case sent         // отправлено в BT
        case delivered    // получатель подтвердил
        case failed
    }
}

// MARK: - MessageContent
enum MessageContent: Codable {
    case text(String)
    case image(Data)    // для будущего использования
    case voice(Data)    // для будущего использования

    var previewText: String {
        switch self {
        case .text(let s):    return s
        case .image:          return "📷 Фото"
        case .voice:          return "🎤 Голосовое"
        }
    }
}

// MARK: - MeshPacket
/// Сетевой пакет — то, что реально передаётся по Bluetooth.
struct MeshPacket: Codable {
    let packetID: UUID        // для дедупликации
    let senderID: UUID
    let recipientID: UUID
    var ttl: Int              // Time-to-Live: уменьшается при каждом хопе
    let payload: Data         // зашифрованное содержимое
    let signature: Data       // подпись отправителя
    let timestamp: Date

    static let maxTTL = 5     // максимум 5 прыжков

    var isExpired: Bool { ttl <= 0 }
}
