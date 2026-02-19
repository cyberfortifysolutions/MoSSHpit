import Foundation
import NIOCore
import NIOPosix

/// UDP transport layer for Mosh, built on NIO DatagramBootstrap.
final class MoshTransport {
    private let host: String
    private let port: Int
    private let crypto: MoshCrypto
    private let eventLoopGroup: EventLoopGroup

    private var channel: Channel?
    private var sequenceNumber: UInt64 = 0
    private var lastServerTimestamp: UInt16 = 0

    var onPacketReceived: ((Data) -> Void)?
    var onError: ((Error) -> Void)?

    init(host: String, port: Int, crypto: MoshCrypto, eventLoopGroup: EventLoopGroup) {
        self.host = host
        self.port = port
        self.crypto = crypto
        self.eventLoopGroup = eventLoopGroup
    }

    func start() async throws {
        let handler = UDPHandler(transport: self)

        let bootstrap = DatagramBootstrap(group: eventLoopGroup)
            .channelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .channelInitializer { channel in
                channel.pipeline.addHandler(handler)
            }

        let channel = try await bootstrap.bind(host: "0.0.0.0", port: 0).get()
        self.channel = channel

        // Connect to the server so we can use write instead of sendto
        let remoteAddress = try SocketAddress.makeAddressResolvingHost(host, port: port)
        try await channel.connect(to: remoteAddress).get()
    }

    func send(_ data: Data) {
        guard let channel = channel else { return }

        sequenceNumber += 1
        let timestamp = currentTimestamp()

        let packet = MoshPacket(
            sequenceNumber: sequenceNumber,
            direction: .clientToServer,
            timestamp: timestamp,
            timestampReply: lastServerTimestamp,
            payload: data
        )

        do {
            let wireData = try packet.serialize(crypto: crypto)
            let remoteAddress = try SocketAddress.makeAddressResolvingHost(host, port: port)
            let envelope = AddressedEnvelope(
                remoteAddress: remoteAddress,
                data: channel.allocator.buffer(bytes: wireData)
            )
            channel.writeAndFlush(envelope, promise: nil)
        } catch {
            onError?(error)
        }
    }

    func stop() {
        channel?.close(promise: nil)
        channel = nil
    }

    fileprivate func handleInbound(_ data: Data) {
        do {
            let packet = try MoshPacket.deserialize(
                data: data,
                direction: .serverToClient,
                crypto: crypto
            )
            lastServerTimestamp = packet.timestamp
            if !packet.payload.isEmpty {
                onPacketReceived?(packet.payload)
            }
        } catch {
            onError?(error)
        }
    }

    private func currentTimestamp() -> UInt16 {
        // Mosh timestamps: 16-bit, milliseconds mod 65536
        let ms = UInt64(Date().timeIntervalSince1970 * 1000)
        return UInt16(ms & 0xFFFF)
    }
}

/// NIO handler for receiving UDP datagrams.
private final class UDPHandler: ChannelInboundHandler {
    typealias InboundIn = AddressedEnvelope<ByteBuffer>

    private weak var transport: MoshTransport?

    init(transport: MoshTransport) {
        self.transport = transport
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let envelope = unwrapInboundIn(data)
        let buffer = envelope.data
        let bytes = Data(buffer.readableBytesView)
        transport?.handleInbound(bytes)
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        transport?.onError?(error)
    }
}
