import Foundation

/// Protocol abstracting SSH and Mosh connections so that views
/// and the terminal bridge are transport-agnostic.
protocol TerminalSession: AnyObject {
    /// Called when data is received from the remote host.
    var onDataReceived: ((Data) -> Void)? { get set }

    /// Called when the session is disconnected (cleanly or due to error).
    var onDisconnected: ((Error?) -> Void)? { get set }

    /// Establish the connection.
    func connect() async throws

    /// Send user input to the remote host.
    func send(_ data: Data)

    /// Notify the remote host of terminal size changes.
    func resize(cols: Int, rows: Int)

    /// Tear down the connection.
    func disconnect()
}
