import Foundation
import SwiftData

@Model
final class HostKeyEntry {
    var id: UUID
    var host: String
    var port: Int
    var keyType: String
    var keyData: Data
    var firstSeen: Date
    var lastSeen: Date

    init(host: String, port: Int, keyType: String, keyData: Data) {
        self.id = UUID()
        self.host = host
        self.port = port
        self.keyType = keyType
        self.keyData = keyData
        self.firstSeen = Date()
        self.lastSeen = Date()
    }

    var hostPortKey: String {
        "\(host):\(port)"
    }
}
