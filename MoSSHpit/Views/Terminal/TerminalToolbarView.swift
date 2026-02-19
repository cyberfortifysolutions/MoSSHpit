import SwiftUI

struct TerminalToolbarView: View {
    let onKey: (SpecialKey) -> Void
    @State private var ctrlActive = false

    private let keys: [SpecialKey] = [.escape, .tab, .ctrl, .up, .down, .left, .right, .pipe, .tilde, .dash]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(keys, id: \.self) { key in
                    Button {
                        handleKeyPress(key)
                    } label: {
                        Text(key.rawValue)
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(keyBackground(for: key))
                            )
                            .foregroundStyle(keyForeground(for: key))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .background(.ultraThinMaterial)
    }

    private func handleKeyPress(_ key: SpecialKey) {
        if key == .ctrl {
            ctrlActive.toggle()
        } else {
            onKey(key)
            ctrlActive = false
        }
    }

    private func keyBackground(for key: SpecialKey) -> Color {
        if key == .ctrl && ctrlActive {
            return .blue
        }
        return Color(.systemGray5)
    }

    private func keyForeground(for key: SpecialKey) -> Color {
        if key == .ctrl && ctrlActive {
            return .white
        }
        return .primary
    }
}
