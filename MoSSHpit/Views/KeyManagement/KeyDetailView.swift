import SwiftUI

struct KeyDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let key: SSHKeyRecord
    @State private var copied = false

    var body: some View {
        NavigationStack {
            List {
                Section("Key Info") {
                    LabeledContent("Name", value: key.name)
                    LabeledContent("Type", value: key.keyType)
                    LabeledContent("Created", value: key.createdAt.formatted(date: .long, time: .shortened))
                    if !key.comment.isEmpty {
                        LabeledContent("Comment", value: key.comment)
                    }
                }

                Section("Public Key") {
                    Text(key.publicKeyString)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .lineLimit(nil)

                    Button {
                        UIPasteboard.general.string = key.publicKeyString
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copied = false
                        }
                    } label: {
                        Label(
                            copied ? "Copied!" : "Copy Public Key",
                            systemImage: copied ? "checkmark" : "doc.on.doc"
                        )
                    }
                }

                Section {
                    Text("Add this public key to ~/.ssh/authorized_keys on your server to enable key-based authentication.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Key Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
