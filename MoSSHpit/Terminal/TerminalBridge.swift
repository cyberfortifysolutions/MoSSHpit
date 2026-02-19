import Foundation
import UIKit
import SwiftTerm

/// Bridges between a TerminalSession (SSH/Mosh) and SwiftTerm's TerminalView.
/// Receives bytes from the network and feeds them to SwiftTerm for rendering.
/// Captures keystrokes from SwiftTerm and sends them to the network.
final class TerminalBridge: NSObject, TerminalViewDelegate {
    private weak var terminalView: TerminalView?
    private var session: (any TerminalSession)?
    private let initialColumns: Int
    private let initialRows: Int

    var onSizeChanged: ((Int, Int) -> Void)?
    var onTitleChanged: ((String) -> Void)?
    var onSessionClosed: (() -> Void)?

    init(columns: Int = 80, rows: Int = 24) {
        self.initialColumns = columns
        self.initialRows = rows
        super.init()
    }

    func attach(terminalView: TerminalView) {
        self.terminalView = terminalView
        terminalView.terminalDelegate = self
    }

    func attach(session: any TerminalSession) {
        self.session = session
        var mutableSession = session
        mutableSession.onDataReceived = { [weak self] data in
            DispatchQueue.main.async {
                let slice = ArraySlice([UInt8](data))
                self?.terminalView?.feed(byteArray: slice)
            }
        }
    }

    func detach() {
        session?.disconnect()
        session = nil
    }

    // MARK: - TerminalViewDelegate

    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        session?.resize(cols: newCols, rows: newRows)
        onSizeChanged?(newCols, newRows)
    }

    func setTerminalTitle(source: TerminalView, title: String) {
        onTitleChanged?(title)
    }

    func send(source: TerminalView, data: ArraySlice<UInt8>) {
        let bytes = Data(data)
        session?.send(bytes)
    }

    func scrolled(source: TerminalView, position: Double) {
        // No-op: scroll position tracking
    }

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {
        // No-op
    }

    func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
        if let url = URL(string: link) {
            DispatchQueue.main.async {
                UIApplication.shared.open(url)
            }
        }
    }

    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {
        // No-op
    }

    func clipboardCopy(source: TerminalView, content: Data) {
        if let text = String(data: content, encoding: .utf8) {
            UIPasteboard.general.string = text
        }
    }
}
