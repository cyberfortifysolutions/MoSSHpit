import Foundation
import SwiftData
import NIOCore
import NIOPosix
import Observation

@Observable
@MainActor
final class TerminalViewModel {
    enum State: Equatable {
        case idle
        case connecting
        case connected
        case disconnected
        case error(String)
    }

    var state: State = .idle
    var terminalTitle: String = ""

    let bridge: TerminalBridge
    let theme: TerminalTheme

    private var session: (any TerminalSession)?
    private let profile: ConnectionProfile
    private let eventLoopGroup: EventLoopGroup
    private let modelContext: ModelContext

    init(
        profile: ConnectionProfile,
        eventLoopGroup: EventLoopGroup,
        modelContext: ModelContext,
        theme: TerminalTheme = .defaultTheme
    ) {
        self.profile = profile
        self.eventLoopGroup = eventLoopGroup
        self.modelContext = modelContext
        self.theme = theme
        self.bridge = TerminalBridge()
        self.terminalTitle = profile.name

        bridge.onTitleChanged = { [weak self] title in
            Task { @MainActor in
                self?.terminalTitle = title
            }
        }

        bridge.onSessionClosed = { [weak self] in
            Task { @MainActor in
                self?.state = .disconnected
            }
        }
    }

    func connect() async {
        state = .connecting

        do {
            let session = try createSession()
            self.session = session

            bridge.attach(session: session)

            try await session.connect()

            session.onDisconnected = { [weak self] error in
                Task { @MainActor in
                    if let error = error {
                        self?.state = .error(error.localizedDescription)
                    } else {
                        self?.state = .disconnected
                    }
                }
            }

            state = .connected

            // Update last connected
            profile.lastConnectedAt = Date()
            try? modelContext.save()

        } catch {
            state = .error(error.localizedDescription)
        }
    }

    func disconnect() {
        bridge.detach()
        session = nil
        state = .disconnected
    }

    func sendSpecialKey(_ key: SpecialKey) {
        guard let data = key.escapeSequence.data(using: .utf8) else { return }
        session?.send(data)
    }

    // MARK: - Session Factory

    private func createSession() throws -> any TerminalSession {
        let hostKeyStore = HostKeyStore(modelContext: modelContext)
        let hostKeyValidator = SSHHostKeyValidator(
            hostKeyStore: hostKeyStore,
            host: profile.host,
            port: profile.port
        )

        let authDelegate = try createAuthDelegate()

        switch profile.protocolType {
        case .ssh:
            return SSHTransport(
                host: profile.host,
                port: profile.port,
                authDelegate: authDelegate,
                hostKeyDelegate: hostKeyValidator,
                eventLoopGroup: eventLoopGroup
            )

        case .mosh:
            return MoshSession(
                host: profile.host,
                sshPort: profile.port,
                authDelegate: authDelegate,
                hostKeyValidator: hostKeyValidator,
                eventLoopGroup: eventLoopGroup
            )
        }
    }

    private func createAuthDelegate() throws -> SSHAuthHandler {
        switch profile.authMethod {
        case .password:
            let password = KeychainManager.shared.retrievePassword(forProfile: profile.id) ?? ""
            return SSHAuthHandler(username: profile.username, password: password)

        case .publicKey:
            guard let keyID = profile.keyID else {
                throw ConnectionError.noKeySelected
            }
            let privateKey = try KeychainManager.shared.retrievePrivateKey(id: keyID)
            return SSHAuthHandler(username: profile.username, privateKey: privateKey)
        }
    }
}

enum ConnectionError: LocalizedError {
    case noKeySelected
    case noPassword

    var errorDescription: String? {
        switch self {
        case .noKeySelected: return "No SSH key selected for this connection"
        case .noPassword: return "No password stored for this connection"
        }
    }
}

/// Special keys for the terminal toolbar.
enum SpecialKey: String, CaseIterable {
    case escape = "Esc"
    case tab = "Tab"
    case ctrl = "Ctrl"
    case up = "↑"
    case down = "↓"
    case left = "←"
    case right = "→"
    case pipe = "|"
    case tilde = "~"
    case dash = "-"

    var escapeSequence: String {
        switch self {
        case .escape: return "\u{1b}"
        case .tab: return "\t"
        case .ctrl: return "" // Ctrl is a modifier, handled separately
        case .up: return "\u{1b}[A"
        case .down: return "\u{1b}[B"
        case .right: return "\u{1b}[C"
        case .left: return "\u{1b}[D"
        case .pipe: return "|"
        case .tilde: return "~"
        case .dash: return "-"
        }
    }
}
