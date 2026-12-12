import SwiftUI
import SwiftData

public struct SettingsView: View {
    @Environment(\.dependencies) private var dependencies
    @Query private var allTrips: [Trip]
    @State private var viewModel = ProfileSettingsViewModel()
    @State private var isBiometricsEnabled: Bool = false
    @State private var backupFile: BackupJSONFile?
    @State private var encryptedBackupFile: BackupJSONFile?
    @State private var backupPassword: String = ""
    @State private var serverSaveTask: Task<Void, Never>?

    private var appVersionLabel: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.2"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "3"
        return "\(version) (\(build))"
    }

    private let privacyPolicyURL = URL(string: "https://github.com/Wacko87/bitacora-viajes-ios/blob/main/PRIVACY.md")!

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section("Perfiles de la Pareja (Crónica a Dos Voces)") {
                    HStack {
                        Circle()
                            .fill(Color(hex: viewModel.partner1.avatarColorHex) ?? .amberAccent)
                            .frame(width: 24, height: 24)
                        TextField("Nombre Pareja 1", text: $viewModel.partner1.name)
                            .onChange(of: viewModel.partner1.name) { _, _ in
                                viewModel.saveProfiles()
                            }
                    }

                    HStack {
                        Circle()
                            .fill(Color(hex: viewModel.partner2.avatarColorHex) ?? .pink)
                            .frame(width: 24, height: 24)
                        TextField("Nombre Pareja 2", text: $viewModel.partner2.name)
                            .onChange(of: viewModel.partner2.name) { _, _ in
                                viewModel.saveProfiles()
                            }
                    }
                }

                Section("Seguridad y Privacidad") {
                    Toggle(
                        "Bloquear con \(dependencies.biometricAuth.biometricTypeString)",
                        isOn: $isBiometricsEnabled
                    )
                    .onChange(of: isBiometricsEnabled) { _, newValue in
                        guard dependencies.biometricAuth.isBiometricsEnabled != newValue else { return }
                        dependencies.biometricAuth.isBiometricsEnabled = newValue
                        dependencies.haptics.notification(.success)
                    }
                }

                Section("Copia de Seguridad y Bóveda") {
                    SecureField("Contraseña para backup cifrado (mín. 6 caracteres)", text: $backupPassword)
                        .onChange(of: backupPassword) { _, newValue in
                            encryptedBackupFile = dependencies.vaultBackup.exportEncryptedVault(trips: allTrips, password: newValue)
                        }

                    if let encrypted = encryptedBackupFile {
                        ShareLink(
                            item: encrypted,
                            preview: SharePreview("Copia Cifrada Bitácora", image: Image(systemName: "lock.doc.fill"))
                        ) {
                            Label("Exportar Bóveda Cifrada (AES-256)", systemImage: "lock.doc.fill")
                                .foregroundStyle(Color.amberAccent)
                        }
                    }

                    if let backup = backupFile {
                        ShareLink(
                            item: backup,
                            preview: SharePreview("Copia de Seguridad Bitácora", image: Image(systemName: "archivebox.fill"))
                        ) {
                            Label("Exportar Bóveda sin cifrar (JSON)", systemImage: "square.and.arrow.up")
                                .foregroundStyle(.secondary)
                        }
                        Text("Aviso: El JSON sin cifrar contiene crónicas, gastos y ubicaciones en texto plano.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Label("Preparando copia de seguridad...", systemImage: "archivebox")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Acerca de Bitácora de Viajes") {
                    HStack {
                        Text("Versión")
                        Spacer()
                        Text(appVersionLabel)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Persistencia")
                        Spacer()
                        Text("SwiftData (Offline-First)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Gabinete 3D")
                        Spacer()
                        Text("ProMotion 120Hz & Haptics")
                            .foregroundStyle(.secondary)
                    }
                    Link(destination: privacyPolicyURL) {
                        Label("Política de Privacidad", systemImage: "hand.raised.fill")
                    }
                }

                Section {
                    DisclosureGroup("Avanzado: Conectar a Servidor Propio") {
                        Text("Bitácora de Viajes funciona 100% en local y sin servidores. Esta opción es exclusiva para usuarios avanzados que deseen sincronizar con su propia infraestructura Fastify / Docker.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 4)

                        Toggle("Activar Conexión Externa", isOn: $viewModel.serverConfig.isEnabled)
                            .onChange(of: viewModel.serverConfig.isEnabled) { _, _ in
                                Task { await viewModel.saveServerConfig() }
                            }

                        if viewModel.serverConfig.isEnabled {
                            TextField("URL Servidor (ej: https://api.tu-servidor.com)", text: $viewModel.serverConfig.serverURL)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.URL)
                                .onChange(of: viewModel.serverConfig.serverURL) { _, _ in
                                    scheduleServerConfigSave()
                                }

                            SecureField("PIN de Acceso / Token", text: $viewModel.serverConfig.apiPin)
                                .onChange(of: viewModel.serverConfig.apiPin) { _, _ in
                                    scheduleServerConfigSave()
                                }

                            Button {
                                Task { await viewModel.testServerConnection() }
                            } label: {
                                if viewModel.isTestingConnection {
                                    ProgressView()
                                } else {
                                    Text("Probar Conexión con Servidor")
                                }
                            }

                            if let message = viewModel.connectionTestMessage {
                                Text(message)
                                    .font(.footnote)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Ajustes")
            .task {
                isBiometricsEnabled = dependencies.biometricAuth.isBiometricsEnabled
                await viewModel.loadSettings()
                backupFile = dependencies.vaultBackup.exportVault(trips: allTrips)
            }
            .onChange(of: allTrips.count) { _, _ in
                backupFile = dependencies.vaultBackup.exportVault(trips: allTrips)
            }
        }
    }

    private func scheduleServerConfigSave() {
        serverSaveTask?.cancel()
        serverSaveTask = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            await viewModel.saveServerConfig()
        }
    }
}
