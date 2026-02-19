import Foundation
import NIOPosix
import Observation

/// Shared NIO EventLoopGroup, injected into the SwiftUI environment.
final class NIOConfiguration: ObservableObject {
    let eventLoopGroup: MultiThreadedEventLoopGroup

    init() {
        self.eventLoopGroup = MultiThreadedEventLoopGroup(numberOfThreads: 2)
    }

    deinit {
        try? eventLoopGroup.syncShutdownGracefully()
    }
}
