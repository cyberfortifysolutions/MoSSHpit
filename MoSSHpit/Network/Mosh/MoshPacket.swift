import Foundation

/// Mosh packet framing.
///
/// Wire format:
/// ```
/// [8 bytes: sequence number (big-endian)] [remaining: encrypted payload]
/// ```
/// The encrypted payload contains the actual terminal data.
/// The nonce for encryption is derived from the direction and sequence number.
struct MoshPacket {
    /// Direction marker for nonce generation.
    enum Direction: UInt64 {
        case clientToServer = 0x8000000000000000
        case serverToClient = 0x0000000000000000
    }

    let sequenceNumber: UInt64
    let payload: Data
    let direction: Direction
    let timestamp: UInt16
    let timestampReply: UInt16

    /// Create a packet to send.
    init(sequenceNumber: UInt64, direction: Direction, timestamp: UInt16, timestampReply: UInt16, payload: Data) {
        self.sequenceNumber = sequenceNumber
        self.direction = direction
        self.timestamp = timestamp
        self.timestampReply = timestampReply
        self.payload = payload
    }

    /// The nonce is direction bit OR'd with the sequence number.
    var nonce: UInt64 {
        direction.rawValue | sequenceNumber
    }

    /// Encode the plaintext payload (before encryption).
    /// Format: [2 bytes timestamp] [2 bytes timestamp-reply] [payload]
    func encodePlaintext() -> Data {
        var data = Data(capacity: 4 + payload.count)
        data.append(UInt8(timestamp >> 8))
        data.append(UInt8(timestamp & 0xFF))
        data.append(UInt8(timestampReply >> 8))
        data.append(UInt8(timestampReply & 0xFF))
        data.append(payload)
        return data
    }

    /// Serialize for wire: [8 bytes seq] [encrypted data].
    func serialize(crypto: MoshCrypto) throws -> Data {
        let plaintext = encodePlaintext()
        let encrypted = try crypto.encrypt(plaintext: plaintext, nonce: nonce)

        var wire = Data(capacity: 8 + encrypted.count)
        // Write sequence number big-endian
        var seq = sequenceNumber.bigEndian
        wire.append(Data(bytes: &seq, count: 8))
        wire.append(encrypted)
        return wire
    }

    /// Parse from wire data.
    static func deserialize(data: Data, direction: Direction, crypto: MoshCrypto) throws -> MoshPacket {
        guard data.count >= 8 + 4 + 16 else {
            throw MoshPacketError.tooShort
        }

        // Read sequence number
        let seqBytes = data.prefix(8)
        let sequenceNumber = seqBytes.withUnsafeBytes { $0.load(as: UInt64.self).bigEndian }

        let nonce = direction.rawValue | sequenceNumber
        let encrypted = data.dropFirst(8)

        let plaintext = try crypto.decrypt(ciphertext: Data(encrypted), nonce: nonce)

        guard plaintext.count >= 4 else {
            throw MoshPacketError.invalidPayload
        }

        let timestamp = UInt16(plaintext[0]) << 8 | UInt16(plaintext[1])
        let timestampReply = UInt16(plaintext[2]) << 8 | UInt16(plaintext[3])
        let payload = plaintext.dropFirst(4)

        return MoshPacket(
            sequenceNumber: sequenceNumber,
            direction: direction,
            timestamp: timestamp,
            timestampReply: timestampReply,
            payload: Data(payload)
        )
    }
}

enum MoshPacketError: LocalizedError {
    case tooShort
    case invalidPayload

    var errorDescription: String? {
        switch self {
        case .tooShort: return "Mosh packet too short"
        case .invalidPayload: return "Invalid Mosh packet payload"
        }
    }
}
