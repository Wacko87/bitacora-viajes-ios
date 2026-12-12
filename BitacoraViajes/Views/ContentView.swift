import SwiftUI
import SwiftData

public struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dependencies) private var dependencies

    @AppStorage("has_completed_onboarding") private var hasCompletedOnboarding: Bool = false
    @AppStorage("selected_tab_index") private var selectedTab: Int = 0
    @State private var showingOnboarding: Bool = false
    @State private var isUnlocked: Bool = false
    @State private var isAppInactive: Bool = false
    @State private var isAuthenticating: Bool = false
    @State private var didCancelAuthentication: Bool = false
    @State private var lockoutMessage: String?

    private let storageWarning: String?

    public init(storageWarning: String? = nil) {
        self.storageWarning = storageWarning
    }

    public var body: some View {
        ZStack {
            Group {
                if isUnlocked || !dependencies.biometricAuth.isBiometricsEnabled {
                    VStack(spacing: 0) {
                        if let storageWarning {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.yellow)
                                Text(storageWarning)
                                    .font(.caption)
                                    .lineLimit(2)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.18))
                        }
                        mainTabView
                    }
                } else {
                    lockScreenView
                }
            }

            // App Switcher privacy curtain when app transitions to .inactive
            if isAppInactive && dependencies.biometricAuth.isBiometricsEnabled && isUnlocked {
                privacyCurtainView
                    .transition(.opacity)
            }
        }
        .task {
            BitacoraViajesApp.seedInitialDataIfNeeded(context: modelContext)
            if !hasCompletedOnboarding {
                showingOnboarding = true
            }
            if dependencies.biometricAuth.isBiometricsEnabled && !isUnlocked {
                await authenticate()
            }
        }
        .sheet(isPresented: $showingOnboarding) {
            OnboardingView(isPresented: $showingOnboarding)
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .inactive:
                if dependencies.biometricAuth.isBiometricsEnabled {
                    isAppInactive = true
                }
            case .background:
                isAppInactive = false
                if dependencies.biometricAuth.isBiometricsEnabled {
                    isUnlocked = false
                    didCancelAuthentication = false
                }
            case .active:
                isAppInactive = false
                if !isUnlocked && !didCancelAuthentication && dependencies.biometricAuth.isBiometricsEnabled {
                    Task { await authenticate() }
                }
            @unknown default:
                break
            }
        }
    }

    private var mainTabView: some View {
        TabView(selection: $selectedTab) {
            TripsListView()
                .tabItem {
                    Label("Viajes", systemImage: "airplane")
                }
                .tag(0)

            NumismaticCabinetView()
                .tabItem {
                    Label("Numismática", systemImage: "circle.circle.fill")
                }
                .tag(1)

            VitrinaView()
                .tabItem {
                    Label("Vitrina", systemImage: "ticket.fill")
                }
                .tag(2)

            PassportView()
                .tabItem {
                    Label("Pasaporte", systemImage: "globe.europe.africa.fill")
                }
                .tag(3)

            SettingsView()
                .tabItem {
                    Label("Ajustes", systemImage: "gearshape.fill")
                }
                .tag(4)
        }
        .tint(.amberAccent)
    }

    private var lockScreenView: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.amberAccent)

            VStack(spacing: 8) {
                Text("Bitácora Protegida")
                    .font(.system(size: 24, weight: .bold))

                Text("Autentícate para acceder a vuestras crónicas y recuerdos privados de viaje.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Button {
                didCancelAuthentication = false
                Task { await authenticate() }
            } label: {
                Label("Desbloquear con \(dependencies.biometricAuth.biometricTypeString)", systemImage: dependencies.biometricAuth.biometricSystemImage)
                    .font(.system(size: 16, weight: .bold))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.amberAccent)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Desbloquear con \(dependencies.biometricAuth.biometricTypeString)")

            if let lockoutMessage {
                Text(lockoutMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }

    private var privacyCurtainView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.amberAccent)
            Text("Bitácora de Viajes")
                .font(.headline)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThickMaterial)
    }

    private func authenticate() async {
        guard !isAuthenticating, !isUnlocked else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        if dependencies.biometricAuth.isLockedOut {
            lockoutMessage = "Demasiados intentos fallidos. Espera \(dependencies.biometricAuth.remainingLockoutSeconds)s antes de reintentar."
            didCancelAuthentication = true
            return
        }

        lockoutMessage = nil
        let success = await dependencies.biometricAuth.authenticate()
        if success {
            didCancelAuthentication = false
            dependencies.haptics.notification(.success)
            withAnimation(.easeInOut(duration: 0.25)) {
                isUnlocked = true
            }
        } else {
            didCancelAuthentication = true
            if dependencies.biometricAuth.isLockedOut {
                lockoutMessage = "Demasiados intentos fallidos. Espera \(dependencies.biometricAuth.remainingLockoutSeconds)s antes de reintentar."
            }
        }
    }
}
