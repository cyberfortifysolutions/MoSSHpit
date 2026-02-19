import SwiftUI
import SwiftData

struct ConnectionListView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: ConnectionListViewModel?
    @State private var showingAddSheet = false
    @State private var editingProfile: ConnectionProfile?
    @State private var connectingProfile: ConnectionProfile?
    @State private var keys: [SSHKeyRecord] = []

    var body: some View {
        NavigationStack {
            Group {
                if let viewModel = viewModel {
                    if viewModel.connections.isEmpty {
                        emptyState
                    } else {
                        connectionsList(viewModel: viewModel)
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("MoSSHpit")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .navigation) {
                    NavigationLink {
                        KeyListView()
                    } label: {
                        Image(systemName: "key.fill")
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                ConnectionFormView(keys: keys) { profile, password in
                    viewModel?.addConnection(profile, password: password)
                }
            }
            .sheet(item: $editingProfile) { profile in
                ConnectionFormView(profile: profile, keys: keys) { profile, password in
                    viewModel?.updateConnection(profile, password: password)
                }
            }
            .fullScreenCover(item: $connectingProfile) { profile in
                TerminalContainerView(profile: profile)
            }
            .onAppear {
                if viewModel == nil {
                    viewModel = ConnectionListViewModel(modelContext: modelContext)
                }
                fetchKeys()
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Connections", systemImage: "terminal")
        } description: {
            Text("Add your first SSH or Mosh connection to get started.")
        } actions: {
            Button("Add Connection") {
                showingAddSheet = true
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func connectionsList(viewModel: ConnectionListViewModel) -> some View {
        List {
            ForEach(viewModel.connections) { profile in
                ConnectionRowView(profile: profile)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewModel.touchLastConnected(profile)
                        connectingProfile = profile
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            viewModel.deleteConnection(profile)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }

                        Button {
                            editingProfile = profile
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        .tint(.blue)
                    }
            }
        }
    }

    private func fetchKeys() {
        let descriptor = FetchDescriptor<SSHKeyRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        keys = (try? modelContext.fetch(descriptor)) ?? []
    }
}
