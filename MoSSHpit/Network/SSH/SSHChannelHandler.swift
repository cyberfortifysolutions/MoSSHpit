import Foundation
import NIOCore
import NIOSSH

/// Handles an SSH channel: requests a PTY, starts a shell, and pipes data.
final class SSHChannelHandler: ChannelDuplexHandler {
    typealias InboundIn = SSHChannelData
    typealias InboundOut = ByteBuffer
    typealias OutboundIn = ByteBuffer
    typealias OutboundOut = SSHChannelData

    var onData: ((Data) -> Void)?
    var onClose: ((Error?) -> Void)?

    private var columns: Int
    private var rows: Int

    init(columns: Int = 80, rows: Int = 24) {
        self.columns = columns
        self.rows = rows
    }

    func handlerAdded(context: ChannelHandlerContext) {
        // Request a PTY
        let ptyRequest = SSHChannelRequestEvent.PseudoTerminalRequest(
            wantReply: true,
            term: "xterm-256color",
            terminalCharacterWidth: columns,
            terminalRowHeight: rows,
            terminalPixelWidth: columns * 8,
            terminalPixelHeight: rows * 16,
            terminalModes: .init([
                // Standard terminal modes
                .ECHO: 1,
                .ICANON: 1,
                .ISIG: 1,
                .ICRNL: 1,
                .OPOST: 1,
            ])
        )

        context.triggerUserOutboundEvent(ptyRequest).whenComplete { [weak self] result in
            switch result {
            case .success:
                // Now request a shell
                let shellRequest = SSHChannelRequestEvent.ShellRequest(wantReply: true)
                context.triggerUserOutboundEvent(shellRequest).whenFailure { error in
                    self?.onClose?(error)
                }
            case .failure(let error):
                self?.onClose?(error)
            }
        }
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let channelData = unwrapInboundIn(data)

        guard case .byteBuffer(let buffer) = channelData.data else { return }

        let bytes = buffer.readableBytesView
        let data = Data(bytes)
        onData?(data)
    }

    func write(context: ChannelHandlerContext, data: NIOAny, promise: EventLoopPromise<Void>?) {
        let buffer = unwrapOutboundIn(data)
        let channelData = SSHChannelData(type: .channel, data: .byteBuffer(buffer))
        context.write(wrapOutboundOut(channelData), promise: promise)
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        onClose?(error)
        context.close(promise: nil)
    }

    func channelInactive(context: ChannelHandlerContext) {
        onClose?(nil)
    }

    func sendWindowChange(context: ChannelHandlerContext, cols: Int, rows: Int) {
        self.columns = cols
        self.rows = rows

        let windowChange = SSHChannelRequestEvent.WindowChangeRequest(
            terminalCharacterWidth: cols,
            terminalRowHeight: rows,
            terminalPixelWidth: cols * 8,
            terminalPixelHeight: rows * 16
        )
        context.triggerUserOutboundEvent(windowChange, promise: nil)
    }
}
