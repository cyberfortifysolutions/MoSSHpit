import Foundation
import NIOCore
import NIOPosix

/// Mosh session: SSH bootstrap → parse MOSH CONNECT → UDP transport.
///
/// Flow:
/// 1. Connect via SSH
/// 2. Execute `mosh-server new -s -c 256 -l LANG=en_US.UTF-8`
/// 3. Parse response: `MOSH CONNECT <port> <key>`
/// 4. Tear down SSH
/// 5. Open UDP transport with AES-128-OCB using the key
final class MoshSession: TerminalSession {
    var onDataReceived: ((Data) -> Void)?
    var onDisconnected: ((Error?) -> Void)?

    private let host: String
    private let sshPort: Int
    private let authDelegate: SSHAuthHandler
    private let hostKeyValidator: SSHHostKeyValidator
    private let eventLoopGroup: EventLoopGroup

    private var sshTransport: SSHTransport?
    private var moshTransport: MoshTransport?

    init(
        host: String,
        sshPort: Int,
        authDelegate: SSHAuthHandler,
        hostKeyValidator: SSHHostKeyValidator,
        eventLoopGroup: EventLoopGroup
    ) {
        self.host = host
        self.sshPort = sshPort
        self.authDelegate = authDelegate
        self.hostKeyValidator = hostKeyValidator
        self.eventLoopGroup = eventLoopGroup
    }

    func connect() async throws {
        // Step 1: SSH connect
        let ssh = SSHTransport(
            host: host,
            port: sshPort,
            authDelegate: authDelegate,
            hostKeyDelegate: hostKeyValidator,
            eventLoopGroup: eventLoopGroup
        )
        sshTransport = ssh
        try await ssh.connect()

        // Step 2: Execute mosh-server
        let command = "mosh-server new -s -c 256 -l LANG=en_US.UTF-8"
        let output = try await ssh.executeCommand(command)

        // Step 3: Parse MOSH CONNECT <port> <key>
        let (moshPort, moshKey) = try parseMoshConnect(output)

        // Step 4: Tear down SSH
        ssh.disconnect()
        sshTransport = nil

        // Step 5: Open UDP transport
        let crypto = try MoshCrypto(base64Key: moshKey)
        let transport = MoshTransport(
            host: host,
            port: moshPort,
            crypto: crypto,
            eventLoopGroup: eventLoopGroup
        )

        transport.onPacketReceived = { [weak self] data in
            self?.onDataReceived?(data)
        }

        transport.onError = { [weak self] error in
            self?.onDisconnected?(error)
        }

        self.moshTransport = transport
        try await transport.start()

        // Send an initial empty packet to establish the connection
        transport.send(Data())
    }

    func send(_ data: Data) {
        moshTransport?.send(data)
    }

    func resize(cols: Int, rows: Int) {
        // Mosh handles resize through its own state synchronization protocol.
        // For the initial implementation, we send a resize command.
        // In a full implementation, this would update the local terminal state
        // and let Mosh's SSP handle synchronization.
        let resizeMsg = "\u{1b}[8;\(rows);\(cols)t"
        if let data = resizeMsg.data(using: .utf8) {
            send(data)
        }
    }

    func disconnect() {
        moshTransport?.stop()
        sshTransport?.disconnect()
        moshTransport = nil
        sshTransport = nil
    }

    // MARK: - Parsing

    /// Parse `MOSH CONNECT <port> <key>` from mosh-server output.
    private func parseMoshConnect(_ output: String) throws -> (port: Int, key: String) {
        let lines = output.components(separatedBy: "\n")

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("MOSH CONNECT") {
                let parts = trimmed.components(separatedBy: " ")
                guard parts.count >= 4,
                      let port = Int(parts[2]) else {
                    throw MoshSessionError.invalidConnectResponse(trimmed)
                }
                let key = parts[3]
                return (port, key)
            }
        }

        throw MoshSessionError.noConnectResponse(output)
    }
}

enum MoshSessionError: LocalizedError {
    case noConnectResponse(String)
    case invalidConnectResponse(String)
    case serverNotFound

    var errorDescription: String? {
        switch self {
        case .noConnectResponse(let output):
            return "mosh-server did not return MOSH CONNECT. Output: \(output.prefix(200))"
        case .invalidConnectResponse(let line):
            return "Invalid MOSH CONNECT response: \(line)"
        case .serverNotFound:
            return "mosh-server not found on remote host"
        }
    }
}
