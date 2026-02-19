import SwiftUI

struct TerminalTheme: Identifiable, Hashable {
    let id: String
    let name: String
    let background: Color
    let foreground: Color
    let cursor: Color
    let fontSize: CGFloat
    let fontName: String

    static let defaultTheme = TerminalTheme(
        id: "default",
        name: "Default",
        background: Color(red: 0.1, green: 0.1, blue: 0.12),
        foreground: Color(red: 0.85, green: 0.85, blue: 0.85),
        cursor: Color(red: 0.4, green: 0.8, blue: 0.4),
        fontSize: 14,
        fontName: "Menlo"
    )

    static let solarizedDark = TerminalTheme(
        id: "solarized-dark",
        name: "Solarized Dark",
        background: Color(red: 0.0, green: 0.17, blue: 0.21),
        foreground: Color(red: 0.51, green: 0.58, blue: 0.59),
        cursor: Color(red: 0.52, green: 0.6, blue: 0.0),
        fontSize: 14,
        fontName: "Menlo"
    )

    static let monokai = TerminalTheme(
        id: "monokai",
        name: "Monokai",
        background: Color(red: 0.16, green: 0.16, blue: 0.16),
        foreground: Color(red: 0.97, green: 0.97, blue: 0.95),
        cursor: Color(red: 0.97, green: 0.15, blue: 0.41),
        fontSize: 14,
        fontName: "Menlo"
    )

    static let allThemes: [TerminalTheme] = [defaultTheme, solarizedDark, monokai]
}
