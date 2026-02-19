import Foundation
import SwiftData
import CryptoKit
import Observation

@Observable
@MainActor
final class KeyManagerViewModel {
    var keys: [SSHKeyRecord] = []
    var isGenerating = false
    var errorMessage: String?
    var successMessage: String?

    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        fetchKeys()
    }

    func fetchKeys() {
        let descriptor = FetchDescriptor<SSHKeyRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        do {
            keys = try modelContext.fetch(descriptor)
        } catch {
            errorMessage = "Failed to load keys: \(error.localizedDescription)"
        }
    }

    func generateKey(name: String, comment: String) {
        isGenerating = true
        errorMessage = nil
        successMessage = nil

        do {
            // Generate Ed25519 key pair
            let privateKey = Curve25519.Signing.PrivateKey()
            let publicKey = privateKey.publicKey

            // Build the SSH public key wire format:
            // [4 bytes: type length] [type string] [4 bytes: key length] [key bytes]
            let typeString = "ssh-ed25519"
            let typeData = typeString.data(using: .utf8)!
            let rawKey = publicKey.rawRepresentation

            var wireFormat = Data()
            wireFormat.appendSSHString(typeData)
            wireFormat.appendSSHString(rawKey)

            // Create the record (metadata only — no private key)
            let keyID = UUID()
            let record = SSHKeyRecord(
                name: name,
                publicKeyData: wireFormat,
                keyType: "Ed25519",
                comment: comment
            )
            // Overwrite the auto-generated ID so it matches keychain
            record.id = keyID

            // Store private key in Keychain
            try KeychainManager.shared.storePrivateKey(privateKey, id: keyID)

            // Store metadata in SwiftData
            modelContext.insert(record)
            try modelContext.save()

            fetchKeys()
            successMessage = "Key '\(name)' generated successfully"

        } catch {
            errorMessage = "Key generation failed: \(error.localizedDescription)"
        }

        isGenerating = false
    }

    func deleteKey(_ record: SSHKeyRecord) {
        do {
            try KeychainManager.shared.deletePrivateKey(id: record.id)
        } catch {
            // Continue even if keychain delete fails
        }

        modelContext.delete(record)
        try? modelContext.save()
        fetchKeys()
    }

    func publicKeyString(for record: SSHKeyRecord) -> String {
        record.publicKeyString
    }
}

extension Data {
    mutating func appendSSHString(_ data: Data) {
        var length = UInt32(data.count).bigEndian
        append(Data(bytes: &length, count: 4))
        append(data)
    }
}
