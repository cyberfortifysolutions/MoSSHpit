import SwiftUI
import SwiftData

struct ConnectionFormView: View {
    @Environment(\.dismiss) private var dismiss

    let existingProfile: ConnectionProfile?
    let keys: [SSHKeyRecord]
    let onSave: (ConnectionProfile, String?) -> Void

    @State private var name = ""
    @State private var host = ""
    @State private var port = "22"
    @State private var username = ""
    @State private var password = ""
    @State private var authMethod: AuthMethod = .password
    @State private var protocolType: ProtocolType = .ssh
    @State private var selectedKeyID: UUID?

    init(
        profile: ConnectionProfile? = nil,
        keys: [SSHKeyRecord] = [],
        onSave: @escaping (ConnectionProfile, String?) -> Void
    ) {
        self.existingProfile = profile
        self.keys = keys
        self.onSave = onSave

        if let profile = profile {
            _name = State(initialValue: profile.name)
            _host = State(initialValue: profile.host)
            _port = State(initialValue: String(profile.port))
            _username = State(initialValue: profile.username)
            _authMethod = State(initialValue: profile.authMethod)
            _protocolType = State(initialValue: profile.protocolType)
            _selectedKeyID = State(initialValue: profile.keyID)
        }
    }

    var isValid: Bool {
        !name.isEmpty && !host.isEmpty && !username.isEmpty && Int(port) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Connection") {
                    TextField("Name", text: $name)
                        .textContentType(.name)
                    TextField("Host", text: $host)
                        .textContentType(.URL)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    TextField("Port", text: $port)
                        .keyboardType(.numberPad)
                    TextField("Username", text: $username)
                        .textContentType(.username)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }

                Section("Protocol") {
                    Picker("Protocol", selection: $protocolType) {
                        ForEach(ProtocolType.allCases) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)

                    if protocolType == .mosh {
                        Text("Mosh requires mosh-server installed on the remote host.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Authentication") {
                    Picker("Method", selection: $authMethod) {
                        ForEach(AuthMethod.allCases) { method in
                            Text(method.displayName).tag(method)
                        }
                    }

                    if authMethod == .password {
                        SecureField("Password", text: $password)
                            .textContentType(.password)
                    } else {
                        if keys.isEmpty {
                            Text("No SSH keys. Generate one in Key Management.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("SSH Key", selection: $selectedKeyID) {
                                Text("Select a key").tag(nil as UUID?)
                                ForEach(keys) { key in
                                    Text(key.name).tag(key.id as UUID?)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(existingProfile == nil ? "New Connection" : "Edit Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveProfile() }
                        .disabled(!isValid)
                }
            }
        }
    }

    private func saveProfile() {
        let portNumber = Int(port) ?? 22

        if let existing = existingProfile {
            existing.name = name
            existing.host = host
            existing.port = portNumber
            existing.username = username
            existing.authMethod = authMethod
            existing.protocolType = protocolType
            existing.keyID = authMethod == .publicKey ? selectedKeyID : nil
            onSave(existing, authMethod == .password ? password : nil)
        } else {
            let profile = ConnectionProfile(
                name: name,
                host: host,
                port: portNumber,
                username: username,
                authMethod: authMethod,
                protocolType: protocolType,
                keyID: authMethod == .publicKey ? selectedKeyID : nil
            )
            onSave(profile, authMethod == .password ? password : nil)
        }

        dismiss()
    }
}
