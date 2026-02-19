import Foundation
import SwiftData

@Model
final class ConnectionProfile {
    var id: UUID
    var name: String
    var host: String
    var port: Int
    var username: String
    var authMethod: AuthMethod
    var protocolType: ProtocolType
    var keyID: UUID?
    var createdAt: Date
    var lastConnectedAt: Date?

    init(
        name: String,
        host: String,
        port: Int = 22,
        username: String,
        authMethod: AuthMethod = .password,
        protocolType: ProtocolType = .ssh,
        keyID: UUID? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.host = host
        self.port = port
        self.username = username
        self.authMethod = authMethod
        self.protocolType = protocolType
        self.keyID = keyID
        self.createdAt = Date()
    }
}
