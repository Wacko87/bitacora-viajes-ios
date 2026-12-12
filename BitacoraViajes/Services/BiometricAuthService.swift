import Foundation
import LocalAuthentication
import OSLog

@MainActor
public final class BiometricAuthService: Sendable {
    public static let shared = BiometricAuthService()

    private let logger = Logger(subsystem: "com.bitacoraviajes.app", category: "Security")
    private let legacyBiometricsKey = "bitacora_biometrics_enabled"
    private let keychainBiometricsKey = "bitacora_biometrics_enabled_secure"
    public private(set) var consecutiveFailures: Int = 0
    public private(set) var lockoutUntil: Date?

    public var isLockedOut: Bool {
        guard let lockoutUntil else { return false }
        return Date() < lockoutUntil
    }

    public var remainingLockoutSeconds: Int {
        guard let lockoutUntil else { return 0 }
        return max(0, Int(ceil(lockoutUntil.timeIntervalSinceNow)))
    }

    public var isBiometricsEnabled: Bool {
        get {
            if let stored = KeychainService.shared.loadString(key: keychainBiometricsKey) {
                return stored == "1"
            }
            // Migrate legacy UserDefaults flag into Keychain on first read
            if UserDefaults.standard.object(forKey: legacyBiometricsKey) != nil {
                let legacyValue = UserDefaults.standard.bool(forKey: legacyBiometricsKey)
                _ = KeychainService.shared.save(key: keychainBiometricsKey, string: legacyValue ? "1" : "0")
                UserDefaults.standard.removeObject(forKey: legacyBiometricsKey)
                return legacyValue
            }
            return false
        }
        set {
            _ = KeychainService.shared.save(key: keychainBiometricsKey, string: newValue ? "1" : "0")
            UserDefaults.standard.removeObject(forKey: legacyBiometricsKey)
            logger.info("Biometric protection setting changed: enabled=\(newValue)")
        }
    }

    private init() {}

    public var isBiometricsAvailable: Bool {
        let context = LAContext()
        var error: NSError?
        let available = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        if let error {
            logger.warning("Biometric hardware check failed: \(error.localizedDescription)")
        }
        return available
    }

    public var biometricTypeString: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Biometría"
        }
    }

    public var biometricSystemImage: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        default: return "lock.fill"
        }
    }

    public func authenticate() async -> Bool {
        guard isBiometricsEnabled else {
            logger.debug("Biometric check skipped (protection is disabled)")
            return true
        }

        if isLockedOut {
            logger.fault("Security Alert: Biometric unlock blocked during active cooldown (\(self.remainingLockoutSeconds)s remaining)")
            return false
        }

        let context = LAContext()
        context.localizedCancelTitle = "Cancelar"

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Desbloquea Bitácora de Viajes para acceder a vuestras crónicas y recuerdos privados."
            )
            if success {
                consecutiveFailures = 0
                lockoutUntil = nil
                logger.info("Biometric authentication successful via \(self.biometricTypeString)")
                return true
            } else {
                handleFailedAttempt(reason: "Policy evaluation returned false")
                return false
            }
        } catch let laError as LAError {
            if laError.code == .userCancel || laError.code == .appCancel {
                logger.notice("Biometric prompt cancelled by user")
            } else {
                handleFailedAttempt(reason: laError.localizedDescription)
            }
            return false
        } catch {
            handleFailedAttempt(reason: error.localizedDescription)
            return false
        }
    }

    private func handleFailedAttempt(reason: String) {
        consecutiveFailures += 1
        logger.error("Security Event: Biometric authentication failed (attempt \(self.consecutiveFailures)): \(reason)")
        if consecutiveFailures >= 3 {
            let cooldownSeconds: TimeInterval = consecutiveFailures == 3 ? 30 : 60
            lockoutUntil = Date().addingTimeInterval(cooldownSeconds)
            logger.fault("Security Alert: \(self.consecutiveFailures) consecutive unauthorized unlock attempts detected! Cooldown \(Int(cooldownSeconds))s active.")
        }
    }
}
