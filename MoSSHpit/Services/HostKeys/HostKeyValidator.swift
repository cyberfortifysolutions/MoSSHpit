import Foundation

/// High-level host key validation with user-facing messages.
struct HostKeyValidationInfo {
    let host: String
    let port: Int
    let keyFingerprint: String
    let result: HostKeyValidationResult
}

/// Generates user-facing fingerprints and messages for host key validation.
enum HostKeyFormatter {
    static func fingerprint(keyData: Data) -> String {
        // SHA256 fingerprint in the same style as OpenSSH
        let hash = keyData.sha256()
        return "SHA256:" + hash.base64EncodedString()
            .trimmingCharacters(in: CharacterSet(charactersIn: "="))
    }

    static func warningMessage(for info: HostKeyValidationInfo) -> String {
        switch info.result {
        case .newHost:
            return """
            The authenticity of host '\(info.host):\(info.port)' can't be established.
            Key fingerprint is \(info.keyFingerprint).
            Are you sure you want to continue connecting?
            """
        case .mismatch:
            return """
            @@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
            @    WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!     @
            @@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
            Host key for \(info.host):\(info.port) has changed!
            New fingerprint: \(info.keyFingerprint)
            This could mean a man-in-the-middle attack.
            """
        case .trusted:
            return ""
        }
    }
}

extension Data {
    func sha256() -> Data {
        var hash = [UInt8](repeating: 0, count: 32)
        _ = self.withUnsafeBytes { bytes in
            CC_SHA256(bytes.baseAddress, CC_LONG(self.count), &hash)
        }
        return Data(hash)
    }
}

// For SHA256 without importing CommonCrypto in the entire module
import CommonCrypto
