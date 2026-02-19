import Foundation
import SwiftData

@Model
final class SSHKeyRecord {
    var id: UUID
    var name: String
    var publicKeyData: Data
    var keyType: String
    var createdAt: Date
    var comment: String

    init(
        name: String,
        publicKeyData: Data,
        keyType: String = "Ed25519",
        comment: String = ""
    ) {
        self.id = UUID()
        self.name = name
        self.publicKeyData = publicKeyData
        self.keyType = keyType
        self.createdAt = Date()
        self.comment = comment
    }

    var publicKeyString: String {
        let base64 = publicKeyData.base64EncodedString()
        let type = "ssh-ed25519"
        let commentSuffix = comment.isEmpty ? "" : " \(comment)"
        return "\(type) \(base64)\(commentSuffix)"
    }
}
