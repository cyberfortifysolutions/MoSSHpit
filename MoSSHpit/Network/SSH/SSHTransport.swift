import Foundation
import NIOCore
import NIOPosix
import NIOSSH
import Crypto

/// Errors specific to SSH transport.
enum SSHTransportError: LocalizedError {
    case connectionFailed(String)
    case channelFailed
    case authenticationFailed
    case disconnected

    var errorDescription: String? {
        switch self {
        case .connectionFailed(let reason): return "SSH connection failed: \(reason)"
        case .channelFailed: return "Failed to open SSH channel"
        case .authenticationFailed: return "Authentication failed"
        case .disconnected: return "SSH session disconnected"
        }
    }
}

/// Manages the full SSH connection lifecycle using SwiftNIO SSH.
final class SSHTransport: TerminalSession {
    var onDataReceived: ((Data) -> Void)?
    var onDisconnected: ((Error?) -> Void)?

    private let host: String
    private let port: Int
    private let authDelegate: SSHAuthHandler
    private let hostKeyDelegate: SSHHostKeyValidator
    private let eventLoopGroup: EventLoopGroup

    private var channel: Channel?
    private var sshChannel: Channel?
    private var channelHandler: SSHChannelHandler?

    init(
        host: String,
        port: Int,
        authDelegate: SSHAuthHandler,
        hostKeyDelegate: SSHHostKeyValidator,
        eventLoopGroup: EventLoopGroup
    ) {
        self.host = host
        self.port = port
        self.authDelegate = authDelegate
        self.hostKeyDelegate = hostKeyDelegate
        self.eventLoopGroup = eventLoopGroup
    }

    func connect() async throws {
        let bootstrap = ClientBootstrap(group: eventLoopGroup)
            .channelInitializer { channel in
                channel.pipeline.addHandlers([
                    NIOSSHHandler(
                        role: .client(
                            .init(
                                userAuthDelegate: self.authDelegate,
                                serverAuthDelegate: self.hostKeyDelegate
                            )
                        ),
                        allocator: channel.allocator,
                        inboundChildChannelInitializer: nil
                    )
                ])
            }
            .channelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .connectTimeout(.seconds(30))

        do {
            let channel = try await bootstrap.connect(host: host, port: port).get()
            self.channel = channel

            // Open a child channel for the shell session
            let childChannel = try await channel.pipeline.handler(type: NIOSSHHandler.self).flatMap { handler in
                let promise = channel.eventLoop.makePromise(of: Channel.self)
                handler.createChannel(promise) { childChannel, channelType in
                    guard channelType == .session else {
                        return channel.eventLoop.makeFailedFuture(SSHTransportError.channelFailed)
                    }
                    let handler = SSHChannelHandler()
                    handler.onData = { [weak self] data in
                        self?.onDataReceived?(data)
                    }
                    handler.onClose = { [weak self] error in
                        self?.onDisconnected?(error)
                    }
                    self.channelHandler = handler
                    return childChannel.pipeline.addHandler(handler)
                }
                return promise.futureResult
            }.get()

            self.sshChannel = childChannel
        } catch {
            throw SSHTransportError.connectionFailed(error.localizedDescription)
        }
    }

    func send(_ data: Data) {
        guard let sshChannel = sshChannel else { return }
        var buffer = sshChannel.allocator.buffer(capacity: data.count)
        buffer.writeBytes(data)
        sshChannel.writeAndFlush(buffer, promise: nil)
    }

    func resize(cols: Int, rows: Int) {
        guard let sshChannel = sshChannel, let handler = channelHandler else { return }
        sshChannel.pipeline.context(handler: handler).whenSuccess { context in
            handler.sendWindowChange(context: context, cols: cols, rows: rows)
        }
    }

    func disconnect() {
        sshChannel?.close(promise: nil)
        channel?.close(promise: nil)
        sshChannel = nil
        channel = nil
    }

    /// Execute a single command and return its output (used for Mosh bootstrap).
    func executeCommand(_ command: String) async throws -> String {
        guard let channel = channel else {
            throw SSHTransportError.disconnected
        }

        return try await withCheckedThrowingContinuation { continuation in
            let promise = channel.eventLoop.makePromise(of: Channel.self)
            channel.pipeline.handler(type: NIOSSHHandler.self).whenSuccess { handler in
                handler.createChannel(promise) { childChannel, channelType in
                    guard channelType == .session else {
                        return channel.eventLoop.makeFailedFuture(SSHTransportError.channelFailed)
                    }

                    var output = Data()
                    let execHandler = SSHChannelHandler()
                    execHandler.onData = { data in
                        output.append(data)
                    }
                    execHandler.onClose = { error in
                        if let error = error {
                            continuation.resume(throwing: error)
                        } else {
                            let text = String(data: output, encoding: .utf8) ?? ""
                            continuation.resume(returning: text)
                        }
                    }

                    return childChannel.pipeline.addHandler(execHandler).flatMap {
                        let execRequest = SSHChannelRequestEvent.ExecRequest(
                            command: command,
                            wantReply: true
                        )
                        return childChannel.triggerUserOutboundEvent(execRequest)
                    }
                }
            }
        }
    }
}

// MARK: - SSHHostKeyValidator

/// Permissive TOFU (Trust On First Use) host key validator.
final class SSHHostKeyValidator: NIOSSHClientServerAuthenticationDelegate {
    private let hostKeyStore: HostKeyStore
    private let host: String
    private let port: Int

    var onHostKeyMismatch: ((String) -> Bool)?

    init(hostKeyStore: HostKeyStore, host: String, port: Int) {
        self.hostKeyStore = hostKeyStore
        self.host = host
        self.port = port
    }

    func validateHostKey(hostKey: NIOSSHPublicKey, validationCompletePromise: EventLoopPromise<Void>) {
        do {
            let keyData = try hostKeyToData(hostKey)
            let keyType = hostKeyType(hostKey)

            let result = hostKeyStore.validate(host: host, port: port, keyType: keyType, keyData: keyData)

            switch result {
            case .trusted, .newHost:
                if case .newHost = result {
                    hostKeyStore.store(host: host, port: port, keyType: keyType, keyData: keyData)
                }
                validationCompletePromise.succeed(())

            case .mismatch:
                if let handler = onHostKeyMismatch, handler(host) {
                    hostKeyStore.update(host: host, port: port, keyType: keyType, keyData: keyData)
                    validationCompletePromise.succeed(())
                } else {
                    validationCompletePromise.fail(SSHTransportError.connectionFailed("Host key mismatch for \(host)"))
                }
            }
        } catch {
            // Accept the key on serialization errors for now (permissive TOFU)
            validationCompletePromise.succeed(())
        }
    }

    private func hostKeyToData(_ key: NIOSSHPublicKey) throws -> Data {
        // Serialize the public key for storage
        var buffer = ByteBufferAllocator().buffer(capacity: 256)
        buffer.writeSSHPublicKey(key)
        return Data(buffer.readableBytesView)
    }

    private func hostKeyType(_ key: NIOSSHPublicKey) -> String {
        // Infer key type from the description since backingKey is internal
        let description = String(describing: key)
        if description.contains("ed25519") {
            return "ssh-ed25519"
        } else if description.contains("P384") {
            return "ecdsa-sha2-nistp384"
        } else if description.contains("P521") {
            return "ecdsa-sha2-nistp521"
        } else {
            return "ecdsa-sha2-nistp256"
        }
    }
}

extension ByteBuffer {
    mutating func writeSSHPublicKey(_ key: NIOSSHPublicKey) {
        // Simple serialization for storage
        let description = String(describing: key)
        self.writeString(description)
    }
}
