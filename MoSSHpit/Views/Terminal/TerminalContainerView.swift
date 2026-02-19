import SwiftUI
import SwiftData
import NIOPosix

struct TerminalContainerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var nioConfig: NIOConfiguration

    let profile: ConnectionProfile

    @State private var viewModel: TerminalViewModel?

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            HStack {
                Button {
                    viewModel?.disconnect()
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(spacing: 1) {
                    Text(viewModel?.terminalTitle ?? profile.name)
                        .font(.headline)
                        .lineLimit(1)

                    statusText
                }

                Spacer()

                // Spacer for symmetry
                Color.clear
                    .frame(width: 28, height: 28)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)

            // Terminal
            if let viewModel = viewModel {
                TerminalViewWrapper(bridge: viewModel.bridge, theme: viewModel.theme)
                    .ignoresSafeArea(.keyboard)

                TerminalToolbarView { key in
                    viewModel.sendSpecialKey(key)
                }
            } else {
                Spacer()
                ProgressView("Initializing...")
                Spacer()
            }
        }
        .background(Color(viewModel?.theme.background ?? TerminalTheme.defaultTheme.background))
        .preferredColorScheme(.dark)
        .onAppear {
            let vm = TerminalViewModel(
                profile: profile,
                eventLoopGroup: nioConfig.eventLoopGroup,
                modelContext: modelContext
            )
            viewModel = vm
            Task {
                await vm.connect()
            }
        }
        .onDisappear {
            viewModel?.disconnect()
        }
    }

    @ViewBuilder
    private var statusText: some View {
        switch viewModel?.state ?? .idle {
        case .idle:
            Text("Idle")
                .font(.caption2)
                .foregroundStyle(.secondary)
        case .connecting:
            HStack(spacing: 4) {
                ProgressView()
                    .scaleEffect(0.6)
                Text("Connecting...")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        case .connected:
            Text("Connected")
                .font(.caption2)
                .foregroundStyle(.green)
        case .disconnected:
            Text("Disconnected")
                .font(.caption2)
                .foregroundStyle(.orange)
        case .error(let msg):
            Text(msg)
                .font(.caption2)
                .foregroundStyle(.red)
                .lineLimit(1)
        }
    }
}
