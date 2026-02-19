import Foundation
import SwiftData

/// Result of host key validation.
enum HostKeyValidationResult {
    case trusted
    case newHost
    case mismatch
}

/// Persists known host keys and provides TOFU validation.
final class HostKeyStore {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func validate(host: String, port: Int, keyType: String, keyData: Data) -> HostKeyValidationResult {
        let existing = fetchEntry(host: host, port: port)

        guard let existing = existing else {
            return .newHost
        }

        if existing.keyData == keyData {
            // Update last seen
            existing.lastSeen = Date()
            try? modelContext.save()
            return .trusted
        }

        return .mismatch
    }

    func store(host: String, port: Int, keyType: String, keyData: Data) {
        let entry = HostKeyEntry(host: host, port: port, keyType: keyType, keyData: keyData)
        modelContext.insert(entry)
        try? modelContext.save()
    }

    func update(host: String, port: Int, keyType: String, keyData: Data) {
        if let existing = fetchEntry(host: host, port: port) {
            existing.keyData = keyData
            existing.keyType = keyType
            existing.lastSeen = Date()
            try? modelContext.save()
        } else {
            store(host: host, port: port, keyType: keyType, keyData: keyData)
        }
    }

    func remove(host: String, port: Int) {
        if let entry = fetchEntry(host: host, port: port) {
            modelContext.delete(entry)
            try? modelContext.save()
        }
    }

    private func fetchEntry(host: String, port: Int) -> HostKeyEntry? {
        let descriptor = FetchDescriptor<HostKeyEntry>(
            predicate: #Predicate { $0.host == host && $0.port == port }
        )
        return try? modelContext.fetch(descriptor).first
    }
}
