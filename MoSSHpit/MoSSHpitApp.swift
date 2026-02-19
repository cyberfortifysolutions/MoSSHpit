import SwiftUI
import SwiftData

@main
struct MoSSHpitApp: App {
    @StateObject private var nioConfig = NIOConfiguration()

    var body: some Scene {
        WindowGroup {
            ConnectionListView()
                .environmentObject(nioConfig)
        }
        .modelContainer(for: [
            ConnectionProfile.self,
            SSHKeyRecord.self,
            HostKeyEntry.self,
        ])
    }
}
