import Foundation

enum AuthMethod: String, Codable, CaseIterable, Identifiable {
    case password
    case publicKey

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .password: return "Password"
        case .publicKey: return "Public Key"
        }
    }
}
