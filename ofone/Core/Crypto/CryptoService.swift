import Foundation
import CryptoKit

/// Управляет ключами и шифрованием сообщений.
/// Использует только нативный Apple CryptoKit — без внешних зависимостей.
///
/// Схема:
///   - Ed25519  → подпись/верификация пакетов
///   - Curve25519 ECDH → обмен ключами (X3DH-lite без сервера)
///   - AES-GCM  → симметричное шифрование payload
final class CryptoService {

    // MARK: - Key storage keys
    private let signingKeyTag   = "com.meshtalk.signingKey"
    private let agreementKeyTag = "com.meshtalk.agreementKey"

    // MARK: - Local keys (loaded once)
    private(set) var signingKey:   Curve25519.Signing.PrivateKey
    private(set) var agreementKey: Curve25519.KeyAgreement.PrivateKey

    // MARK: - Public key data (для передачи контактам)
    var signingPublicKeyData: Data {
        signingKey.publicKey.rawRepresentation
    }

    // MARK: - Init
    init() {
        // Загружаем или генерируем ключи
        signingKey   = Self.loadOrCreate(tag: "signing",   type: Curve25519.Signing.PrivateKey.self)
        agreementKey = Self.loadOrCreate(tag: "agreement", type: Curve25519.KeyAgreement.PrivateKey.self)
    }

    // MARK: - Encrypt

    /// Шифрует данные для получателя с использованием ECDH + AES-GCM.
    func encrypt(_ plaintext: Data, for recipientPublicKeyData: Data) throws -> Data {
        let recipientPubKey = try Curve25519.KeyAgreement.PublicKey(
            rawRepresentation: recipientPublicKeyData
        )

        // ECDH → общий секрет
        let sharedSecret = try agreementKey.sharedSecretFromKeyAgreement(with: recipientPubKey)

        // Derive 256-bit key
        let symmetricKey = sharedSecret.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: "MeshTalkV1".data(using: .utf8)!,
            sharedInfo: Data(),
            outputByteCount: 32
        )

        // AES-GCM encrypt
        let sealedBox = try AES.GCM.seal(plaintext, using: symmetricKey)
        return sealedBox.combined!
    }

    // MARK: - Decrypt

    func decrypt(_ ciphertext: Data, from senderPublicKeyData: Data) throws -> Data {
        let senderPubKey = try Curve25519.KeyAgreement.PublicKey(
            rawRepresentation: senderPublicKeyData
        )

        let sharedSecret = try agreementKey.sharedSecretFromKeyAgreement(with: senderPubKey)

        let symmetricKey = sharedSecret.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: "MeshTalkV1".data(using: .utf8)!,
            sharedInfo: Data(),
            outputByteCount: 32
        )

        let sealedBox = try AES.GCM.SealedBox(combined: ciphertext)
        return try AES.GCM.open(sealedBox, using: symmetricKey)
    }

    // MARK: - Sign / Verify

    func sign(_ data: Data) throws -> Data {
        try signingKey.signature(for: data)
    }

    func verify(signature: Data, for data: Data, from publicKeyData: Data) -> Bool {
        guard let pubKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData) else {
            return false
        }
        return pubKey.isValidSignature(signature, for: data)
    }

    // MARK: - Key persistence (Keychain)

    private static func loadOrCreate<T: KeyProtocol>(tag: String, type: T.Type) -> T {
        let keychainKey = "com.meshtalk.\(tag)"
        if let data = KeychainHelper.load(key: keychainKey),
           let key = try? T(rawRepresentation: data) {
            return key
        }
        let key = T()
        try? KeychainHelper.save(key: keychainKey, data: key.rawRepresentation)
        return key
    }
}

// MARK: - KeyProtocol
/// Вспомогательный протокол чтобы обобщить load/create для разных типов ключей
protocol KeyProtocol {
    init()
    init(rawRepresentation: Data) throws
    var rawRepresentation: Data { get }
}

extension Curve25519.Signing.PrivateKey: KeyProtocol {}
extension Curve25519.KeyAgreement.PrivateKey: KeyProtocol {}

// MARK: - KeychainHelper
enum KeychainHelper {
    static func save(key: String, data: Data) throws {
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String:   data
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load(key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String:  true,
            kSecMatchLimit as String:  kSecMatchLimitOne
        ]
        var result: AnyObject?
        SecItemCopyMatching(query as CFDictionary, &result)
        return result as? Data
    }
}
