import Foundation

public struct ServerConfig: Codable, Sendable {
    public var serverURL: String
    public var apiPin: String
    public var isEnabled: Bool

    public init(serverURL: String = "", apiPin: String = "", isEnabled: Bool = false) {
        self.serverURL = serverURL
        self.apiPin = apiPin
        self.isEnabled = isEnabled
    }
}

public actor APISyncService {
    public static let shared = APISyncService()

    private let configKey = "bitacora_server_config"
    private let keychainPinKey = "bitacora_server_api_pin"
    private var lastConnectionAttempt: Date?
    private let secureSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 5.0
        config.timeoutIntervalForResource = 10.0
        return URLSession(configuration: config)
    }()

    private init() {}

    public func loadConfig() -> ServerConfig {
        let securePin = KeychainService.shared.loadString(key: keychainPinKey) ?? ""
        guard let data = UserDefaults.standard.data(forKey: configKey),
              var config = try? JSONDecoder().decode(ServerConfig.self, from: data) else {
            return ServerConfig(serverURL: "", apiPin: securePin, isEnabled: false)
        }
        config.apiPin = securePin
        return config
    }

    public func saveConfig(_ config: ServerConfig) {
        // Store sensitive token securely in Keychain
        if !config.apiPin.isEmpty {
            _ = KeychainService.shared.save(key: keychainPinKey, string: config.apiPin)
        } else {
            KeychainService.shared.delete(key: keychainPinKey)
        }

        // Store non-sensitive metadata in UserDefaults with sanitized PIN and enforced HTTPS
        var sanitizedConfig = config
        sanitizedConfig.apiPin = "" // Stripped from UserDefaults
        let rawURL = sanitizedConfig.serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rawURL.isEmpty {
            let lower = rawURL.lowercased()
            if lower.hasPrefix("http://") {
                sanitizedConfig.serverURL = "https://" + rawURL.dropFirst("http://".count)
            } else if !lower.contains("://") {
                sanitizedConfig.serverURL = "https://\(rawURL)"
            } else {
                sanitizedConfig.serverURL = rawURL
            }
        }
        if let data = try? JSONEncoder().encode(sanitizedConfig) {
            UserDefaults.standard.set(data, forKey: configKey)
        }
    }

    // Punto 19: Rate Limiting / Throttling (cooldown de 2 segundos entre intentos de conexión)
    public func checkRateLimit() -> (allowed: Bool, message: String) {
        let now = Date()
        if let last = lastConnectionAttempt, now.timeIntervalSince(last) < 2.0 {
            return (false, "Límite de intentos: Por seguridad, espera 2 segundos antes de volver a probar la conexión.")
        }
        lastConnectionAttempt = now
        return (true, "")
    }

    public func testConnection(url: String, pin: String) async -> (success: Bool, message: String) {
        // Punto 18: HTTPS obligatorio (validación de esquema seguro y host válido antes de procesar)
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let server = URL(string: trimmed),
              let scheme = server.scheme?.lowercased(),
              scheme == "https",
              let host = server.host?.lowercased(),
              !host.isEmpty else {
            return (false, "Seguridad HTTPS obligatoria: Solo se admiten conexiones seguras con host válido que comiencen con 'https://'")
        }

        if Self.isBlockedHost(host) {
            return (false, "Host no permitido: Por seguridad se bloquean direcciones loopback o link-local.")
        }

        let rateCheck = checkRateLimit()
        if !rateCheck.allowed {
            return (false, rateCheck.message)
        }

        let pingURL = server.appendingPathComponent("api/auth/status")
        var request = URLRequest(url: pingURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 5.0
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if !pin.isEmpty {
            request.addValue("Bearer \(pin)", forHTTPHeaderField: "Authorization")
        }

        do {
            let (_, response) = try await secureSession.data(for: request)
            if let http = response as? HTTPURLResponse {
                if (200...299).contains(http.statusCode) {
                    return (true, "Servidor detectado y autenticado correctamente")
                }
                if http.statusCode == 401 || http.statusCode == 403 {
                    return (false, "PIN o token rechazado por el servidor (HTTP \(http.statusCode))")
                }
                return (false, "El servidor respondió con código inesperado (HTTP \(http.statusCode))")
            }
            return (false, "Respuesta no válida del servidor")
        } catch {
            return (false, "Error al conectar: \(error.localizedDescription)")
        }
    }

    private static func isBlockedHost(_ host: String) -> Bool {
        let blockedExact = ["localhost", "127.0.0.1", "0.0.0.0", "::1"]
        if blockedExact.contains(host) { return true }
        if host.hasPrefix("127.") || host.hasPrefix("169.254.") { return true }
        return false
    }
}
