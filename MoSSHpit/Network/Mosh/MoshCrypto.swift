import Foundation
import CryptoSwift

/// AES-128-OCB encryption/decryption as required by the Mosh protocol.
/// Mosh uses AES-128-OCB with a 12-byte nonce.
final class MoshCrypto {
    private let key: [UInt8] // 16 bytes

    /// Initialize with the base64-encoded key from `MOSH CONNECT`.
    init(base64Key: String) throws {
        guard let keyData = Data(base64Encoded: base64Key) else {
            throw MoshCryptoError.invalidKey
        }
        guard keyData.count == 16 else {
            throw MoshCryptoError.invalidKeyLength(keyData.count)
        }
        self.key = [UInt8](keyData)
    }

    init(keyBytes: [UInt8]) throws {
        guard keyBytes.count == 16 else {
            throw MoshCryptoError.invalidKeyLength(keyBytes.count)
        }
        self.key = keyBytes
    }

    /// Encrypt plaintext with the given nonce.
    /// Returns: ciphertext + 16-byte tag.
    func encrypt(plaintext: Data, nonce: UInt64) throws -> Data {
        let nonceBytes = nonceToBytes(nonce)

        let ocb = OCB(nonce: nonceBytes, tagLength: 16)
        let aes = try AES(key: key, blockMode: ocb, padding: .noPadding)

        let encrypted = try aes.encrypt([UInt8](plaintext))
        return Data(encrypted)
    }

    /// Decrypt ciphertext+tag with the given nonce.
    /// Returns: plaintext.
    func decrypt(ciphertext: Data, nonce: UInt64) throws -> Data {
        let nonceBytes = nonceToBytes(nonce)

        let ocb = OCB(nonce: nonceBytes, tagLength: 16)
        let aes = try AES(key: key, blockMode: ocb, padding: .noPadding)

        let decrypted = try aes.decrypt([UInt8](ciphertext))
        return Data(decrypted)
    }

    /// Convert a 64-bit nonce to 12 bytes (Mosh format).
    private func nonceToBytes(_ nonce: UInt64) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 12)
        // Nonce is placed in the last 8 bytes, big-endian
        for i in 0..<8 {
            bytes[4 + i] = UInt8((nonce >> (56 - i * 8)) & 0xFF)
        }
        return bytes
    }
}

enum MoshCryptoError: LocalizedError {
    case invalidKey
    case invalidKeyLength(Int)
    case encryptionFailed
    case decryptionFailed

    var errorDescription: String? {
        switch self {
        case .invalidKey: return "Invalid Mosh encryption key"
        case .invalidKeyLength(let n): return "Invalid key length: \(n) (expected 16)"
        case .encryptionFailed: return "Mosh encryption failed"
        case .decryptionFailed: return "Mosh decryption failed"
        }
    }
}
