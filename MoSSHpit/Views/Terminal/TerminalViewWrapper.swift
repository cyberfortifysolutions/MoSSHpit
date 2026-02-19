import SwiftUI
import SwiftTerm

/// Wraps SwiftTerm's UIKit TerminalView for use in SwiftUI.
struct TerminalViewWrapper: UIViewRepresentable {
    let bridge: TerminalBridge
    let theme: TerminalTheme

    func makeUIView(context: Context) -> TerminalView {
        let terminalView = TerminalView()
        terminalView.backgroundColor = UIColor(theme.background)
        terminalView.nativeBackgroundColor = UIColor(theme.background)
        terminalView.nativeForegroundColor = UIColor(theme.foreground)
        terminalView.caretColor = UIColor(theme.cursor)

        if let font = UIFont(name: theme.fontName, size: theme.fontSize) {
            terminalView.font = font
        }

        bridge.attach(terminalView: terminalView)

        return terminalView
    }

    func updateUIView(_ uiView: TerminalView, context: Context) {
        // Theme changes can be applied here if needed
    }
}
