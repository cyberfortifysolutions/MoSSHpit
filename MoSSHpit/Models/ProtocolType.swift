import Foundation

enum ProtocolType: String, Codable, CaseIterable, Identifiable {
    case ssh
    case mosh

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ssh: return "SSH"
        case .mosh: return "Mosh"
        }
    }

    var defaultPort: Int {
        switch self {
        case .ssh: return 22
        case .mosh: return 22 // Mosh bootstraps over SSH
        }
    }
}
