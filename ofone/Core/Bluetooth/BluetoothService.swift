import Foundation
import MultipeerConnectivity
import Combine

/// Отвечает за обнаружение устройств и передачу данных по Bluetooth
/// через MultipeerConnectivity (работает без интернета, дальность ~70м).
final class BluetoothService: NSObject, ObservableObject {

    // MARK: - Public state
    @Published var nearbyPeers: [MCPeerID: Contact] = [:]
    @Published var connectionState: ConnectionState = .idle

    enum ConnectionState {
        case idle, scanning, advertising, connected(Int) // Int = кол-во пиров
    }

    // MARK: - Dependencies
    weak var meshRouter: MeshRouter?

    // MARK: - MPC internals
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var localPeerID: MCPeerID?

    private let serviceType = "meshtalk-v1"  // max 15 символов, только a-z0-9-
    private var localUser: LocalUser?

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Setup

    func startAdvertising(user: LocalUser) {
        self.localUser = user
        let peerID = MCPeerID(displayName: user.id.uuidString)
        self.localPeerID = peerID

        session = MCSession(
            peer: peerID,
            securityIdentity: nil,
            encryptionPreference: .required   // MPC даёт базовое шифрование транспорта
        )
        session?.delegate = self

        let discoveryInfo: [String: String] = [
            "name":   user.displayName,
            "emoji":  user.avatarEmoji,
            "pubkey": user.publicKeyData.base64EncodedString()
        ]

        advertiser = MCNearbyServiceAdvertiser(
            peer: peerID,
            discoveryInfo: discoveryInfo,
            serviceType: serviceType
        )
        advertiser?.delegate = self
        advertiser?.startAdvertisingPeer()
    }

    func startScanning() {
        guard let peerID = localPeerID else { return }
        browser = MCNearbyServiceBrowser(peer: peerID, serviceType: serviceType)
        browser?.delegate = self
        browser?.startBrowsingForPeers()
        connectionState = .scanning
    }

    func stopAll() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
        connectionState = .idle
    }

    // MARK: - Send

    /// Отправляет зашифрованный MeshPacket конкретному пиру или всем.
    func send(packet: MeshPacket, to recipientPeerID: MCPeerID? = nil) throws {
        guard let session = session, !session.connectedPeers.isEmpty else {
            throw BTError.noConnectedPeers
        }

        let data = try JSONEncoder().encode(packet)
        let targets = recipientPeerID.map { [$0] } ?? session.connectedPeers

        try session.send(data, toPeers: targets, with: .reliable)
    }

    // MARK: - Errors

    enum BTError: Error {
        case noConnectedPeers
        case encodingFailed
        case notInitialized
    }
}

// MARK: - MCSessionDelegate
extension BluetoothService: MCSessionDelegate {

    func session(_ session: MCSession,
                 peer peerID: MCPeerID,
                 didChange state: MCSessionState) {
        DispatchQueue.main.async {
            let count = session.connectedPeers.count
            self.connectionState = count > 0 ? .connected(count) : .scanning

            if state == .notConnected {
                // Помечаем контакт как не рядом
                if let contact = self.nearbyPeers[peerID] {
                    var updated = contact
                    updated.isNearby = false
                    self.nearbyPeers[peerID] = updated
                }
            }
        }
    }

    func session(_ session: MCSession,
                 didReceive data: Data,
                 fromPeer peerID: MCPeerID) {
        guard let packet = try? JSONDecoder().decode(MeshPacket.self, from: data) else { return }
        // Передаём в MeshRouter для дальнейшей обработки
        meshRouter?.receive(packet: packet, from: peerID)
    }

    // Unused but required
    func session(_ session: MCSession, didReceive stream: InputStream,
                 withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String,
                 fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String,
                 fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - MCNearbyServiceAdvertiserDelegate
extension BluetoothService: MCNearbyServiceAdvertiserDelegate {

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser,
                    didReceiveInvitationFromPeer peerID: MCPeerID,
                    withContext context: Data?,
                    invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        // Автоматически принимаем все входящие соединения
        invitationHandler(true, session)
    }
}

// MARK: - MCNearbyServiceBrowserDelegate
extension BluetoothService: MCNearbyServiceBrowserDelegate {

    func browser(_ browser: MCNearbyServiceBrowser,
                 foundPeer peerID: MCPeerID,
                 withDiscoveryInfo info: [String: String]?) {
        guard
            let info = info,
            let name = info["name"],
            let emoji = info["emoji"],
            let pubkeyStr = info["pubkey"],
            let pubkeyData = Data(base64Encoded: pubkeyStr)
        else { return }

        let contact = Contact(
            id: UUID(uuidString: peerID.displayName) ?? UUID(),
            displayName: name,
            avatarEmoji: emoji,
            publicKeyData: pubkeyData,
            lastSeen: Date(),
            isNearby: true,
            addedAt: Date()
        )

        DispatchQueue.main.async {
            self.nearbyPeers[peerID] = contact
        }

        // Приглашаем в сессию
        browser.invitePeer(peerID, to: session!, withContext: nil, timeout: 10)
    }

    func browser(_ browser: MCNearbyServiceBrowser,
                 lostPeer peerID: MCPeerID) {
        DispatchQueue.main.async {
            self.nearbyPeers[peerID]?.isNearby = false
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser,
                 didNotStartBrowsingForPeers error: Error) {
        print("[BT] Browse error: \(error)")
    }
}
