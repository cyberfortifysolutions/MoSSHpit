import SwiftUI

struct KeyGenerationView: View {
    @Environment(\.dismiss) private var dismiss

    let viewModel: KeyManagerViewModel

    @State private var keyName = ""
    @State private var comment = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Key Details") {
                    TextField("Key Name", text: $keyName)
                        .autocapitalization(.none)

                    TextField("Comment (optional)", text: $comment)
                        .autocapitalization(.none)
                }

                Section {
                    HStack {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.blue)
                        Text("Generates an Ed25519 key pair. The private key is stored securely in the iOS Keychain.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Generate SSH Key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Generate") {
                        viewModel.generateKey(name: keyName, comment: comment)
                        if viewModel.errorMessage == nil {
                            dismiss()
                        }
                    }
                    .disabled(keyName.isEmpty || viewModel.isGenerating)
                }
            }
        }
    }
}
