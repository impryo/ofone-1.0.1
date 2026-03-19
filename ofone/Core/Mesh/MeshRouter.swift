import Foundation
import MultipeerConnectivity
import Combine

/// Получает пакеты от BluetoothService, проверяет подпись,
/// расшифровывает если для нас, или ретранслирует дальше (mesh-hop).
final class MeshRouter: ObservableObject {

    // MARK: - Dependencies
    weak var cryptoService:   CryptoService?
    weak var storageService:  StorageService?
    weak var bluetoothService: BluetoothService?

    // MARK: - Deduplication cache (packetID → expiry)
    private var seenPackets: [UUID: Date] = [:]
    private let cacheExpirySeconds: TimeInterval = 300 // 5 минут

    // MARK: - Incoming message publisher
    let incomingMessage = PassthroughSubject<Message, Never>()

    // MARK: - Send

    /// Создаёт и отправляет зашифрованный пакет контакту.
    func sendMessage(_ content: MessageContent, to contact: Contact, from user: LocalUser) throws -> Message {
        guard let crypto = cryptoService else { throw MeshError.serviceUnavailable }

        let message = Message(
            id: UUID(),
            conversationID: conversationID(for: contact, user: user),
            senderID: user.id,
            content: content,
            status: .sending,
            sentAt: Date()
        )

        let payloadData = try JSONEncoder().encode(content)
        let encrypted   = try crypto.encrypt(payloadData, for: contact.publicKeyData)
        let signature   = try crypto.sign(encrypted)

        let packet = MeshPacket(
            packetID: UUID(),
            senderID: user.id,
            recipientID: contact.id,
            ttl: MeshPacket.maxTTL,
            payload: encrypted,
            signature: signature,
            timestamp: Date()
        )

        try bluetoothService?.send(packet: packet)
        return message
    }

    // MARK: - Receive

    func receive(packet: MeshPacket, from peer: MCPeerID) {
        // 1. Дедупликация
        cleanExpiredCache()
        guard seenPackets[packet.packetID] == nil else { return }
        seenPackets[packet.packetID] = Date().addingTimeInterval(cacheExpirySeconds)

        // 2. TTL check
        guard !packet.isExpired else { return }

        // 3. Получатель — мы?
        if let user = storageService?.loadLocalUser(), packet.recipientID == user.id {
            processIncoming(packet: packet)
        } else {
            // Ретрансляция с уменьшенным TTL
            relay(packet: packet)
        }
    }

    // MARK: - Private

    private func processIncoming(packet: MeshPacket) {
        guard
            let crypto  = cryptoService,
            let storage = storageService,
            let contact = storage.loadContact(id: packet.senderID)
        else { return }

        // Верифицируем подпись
        guard crypto.verify(
            signature: packet.signature,
            for: packet.payload,
            from: contact.publicKeyData
        ) else {
            print("[Mesh] ⚠️ Invalid signature from \(packet.senderID)")
            return
        }

        // Расшифровываем
        guard
            let plaintext = try? crypto.decrypt(packet.payload, from: contact.publicKeyData),
            let content   = try? JSONDecoder().decode(MessageContent.self, from: plaintext)
        else { return }

        let message = Message(
            id: UUID(),
            conversationID: UUID(), // storage определит правильный ID
            senderID: packet.senderID,
            content: content,
            status: .delivered,
            sentAt: packet.timestamp,
            deliveredAt: Date()
        )

        DispatchQueue.main.async {
            self.incomingMessage.send(message)
        }
    }

    private func relay(packet: MeshPacket) {
        var forwarded = packet
        forwarded = MeshPacket(
            packetID: packet.packetID,
            senderID: packet.senderID,
            recipientID: packet.recipientID,
            ttl: packet.ttl - 1,
            payload: packet.payload,
            signature: packet.signature,
            timestamp: packet.timestamp
        )
        try? bluetoothService?.send(packet: forwarded)
    }

    private func cleanExpiredCache() {
        let now = Date()
        seenPackets = seenPackets.filter { $0.value > now }
    }

    private func conversationID(for contact: Contact, user: LocalUser) -> UUID {
        // Детерминированный ID: всегда одинаковый для пары пользователей
        let sorted = [user.id.uuidString, contact.id.uuidString].sorted()
        let combined = sorted.joined()
        return UUID(uuidString: String(combined.prefix(36))) ?? UUID()
    }

    enum MeshError: Error {
        case serviceUnavailable
        case encryptionFailed
    }
}
