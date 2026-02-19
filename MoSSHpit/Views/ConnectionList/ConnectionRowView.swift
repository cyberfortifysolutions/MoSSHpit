import SwiftUI

struct ConnectionRowView: View {
    let profile: ConnectionProfile

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: profile.protocolType == .mosh ? "bolt.fill" : "terminal.fill")
                .font(.title2)
                .foregroundStyle(profile.protocolType == .mosh ? .orange : .blue)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name)
                    .font(.headline)

                Text("\(profile.username)@\(profile.host):\(profile.port)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(profile.protocolType.displayName)
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(profile.protocolType == .mosh ? .orange.opacity(0.15) : .blue.opacity(0.15))
                    )

                if let lastConnected = profile.lastConnectedAt {
                    Text(lastConnected, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
