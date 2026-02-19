import SwiftUI
import SwiftData

struct KeyListView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: KeyManagerViewModel?
    @State private var showingGenerateSheet = false
    @State private var selectedKey: SSHKeyRecord?

    var body: some View {
        Group {
            if let viewModel = viewModel {
                if viewModel.keys.isEmpty {
                    ContentUnavailableView {
                        Label("No SSH Keys", systemImage: "key")
                    } description: {
                        Text("Generate an Ed25519 key pair to use public key authentication.")
                    } actions: {
                        Button("Generate Key") {
                            showingGenerateSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(viewModel.keys) { key in
                            Button {
                                selectedKey = key
                            } label: {
                                KeyRowView(key: key)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    viewModel.deleteKey(key)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("SSH Keys")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingGenerateSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingGenerateSheet) {
            if let viewModel = viewModel {
                KeyGenerationView(viewModel: viewModel)
            }
        }
        .sheet(item: $selectedKey) { key in
            KeyDetailView(key: key)
        }
        .onAppear {
            if viewModel == nil {
                viewModel = KeyManagerViewModel(modelContext: modelContext)
            }
        }
    }
}

struct KeyRowView: View {
    let key: SSHKeyRecord

    var body: some View {
        HStack {
            Image(systemName: "key.fill")
                .foregroundStyle(.yellow)

            VStack(alignment: .leading, spacing: 2) {
                Text(key.name)
                    .font(.headline)
                    .foregroundStyle(.primary)

                Text("\(key.keyType) - \(key.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}
