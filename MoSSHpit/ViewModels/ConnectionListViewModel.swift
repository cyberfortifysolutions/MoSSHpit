import Foundation
import SwiftData
import Observation

@Observable
@MainActor
final class ConnectionListViewModel {
    var connections: [ConnectionProfile] = []
    var errorMessage: String?

    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        fetchConnections()
    }

    func fetchConnections() {
        let descriptor = FetchDescriptor<ConnectionProfile>(
            sortBy: [SortDescriptor(\.lastConnectedAt, order: .reverse), SortDescriptor(\.name)]
        )
        do {
            connections = try modelContext.fetch(descriptor)
        } catch {
            errorMessage = "Failed to load connections: \(error.localizedDescription)"
        }
    }

    func addConnection(_ profile: ConnectionProfile, password: String?) {
        modelContext.insert(profile)
        try? modelContext.save()

        if let password = password, !password.isEmpty, profile.authMethod == .password {
            try? KeychainManager.shared.storePassword(password, forProfile: profile.id)
        }

        fetchConnections()
    }

    func updateConnection(_ profile: ConnectionProfile, password: String?) {
        if let password = password, !password.isEmpty, profile.authMethod == .password {
            try? KeychainManager.shared.storePassword(password, forProfile: profile.id)
        }
        try? modelContext.save()
        fetchConnections()
    }

    func deleteConnection(_ profile: ConnectionProfile) {
        KeychainManager.shared.deletePassword(forProfile: profile.id)
        modelContext.delete(profile)
        try? modelContext.save()
        fetchConnections()
    }

    func touchLastConnected(_ profile: ConnectionProfile) {
        profile.lastConnectedAt = Date()
        try? modelContext.save()
    }
}
