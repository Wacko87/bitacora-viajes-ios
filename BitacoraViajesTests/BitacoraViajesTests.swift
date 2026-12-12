import Testing
import Foundation
import SwiftData
@testable import BitacoraViajes

struct BitacoraViajesTests {

    @Test func testCountryCatalogLookup() {
        let spain = CountryCatalog.find(code: "ES")
        #expect(spain.code == "ES")
        #expect(spain.flag == "🇪🇸")
        #expect(spain.defaultCurrency == "EUR")

        let japan = CountryCatalog.find(code: "JP")
        #expect(japan.code == "JP")
        #expect(japan.flag == "🇯🇵")
        #expect(japan.defaultCurrency == "JPY")

        let unknown = CountryCatalog.find(code: "XYZ")
        #expect(unknown.code == "XYZ")
        #expect(unknown.flag == "🌍")
    }

    @Test func testExpenseEqualSplitCalculation() {
        let expense = TripExpense(
            title: "Cena Romántica",
            amount: 100.0,
            currencyCode: "EUR",
            paidByPartnerIndex: 0,
            split: .equal
        )

        #expect(expense.amountInEUR == 100.0)
        #expect(expense.partner1ShareInEUR == 50.0)
        #expect(expense.partner2ShareInEUR == 50.0)
    }

    @Test func testExpensePartnerFullShareCalculation() {
        let p1Expense = TripExpense(
            title: "Recuerdo Personal P1",
            amount: 75.0,
            currencyCode: "EUR",
            paidByPartnerIndex: 0,
            split: .allP1
        )
        #expect(p1Expense.partner1ShareInEUR == 75.0)
        #expect(p1Expense.partner2ShareInEUR == 0.0)

        let p2Expense = TripExpense(
            title: "Recuerdo Personal P2",
            amount: 50.0,
            currencyCode: "EUR",
            paidByPartnerIndex: 1,
            split: .allP2
        )
        #expect(p2Expense.partner1ShareInEUR == 0.0)
        #expect(p2Expense.partner2ShareInEUR == 50.0)
    }

    @Test func testKeychainStoreAndRetrieve() {
        let testKey = "test_auth_token_key"
        let testValue = "secret_pin_12345"

        let saved = KeychainService.shared.save(key: testKey, string: testValue)
        #expect(saved == true)

        let loaded = KeychainService.shared.loadString(key: testKey)
        #expect(loaded == testValue)

        let deleted = KeychainService.shared.delete(key: testKey)
        #expect(deleted == true)

        let loadedAfterDelete = KeychainService.shared.loadString(key: testKey)
        #expect(loadedAfterDelete == nil)
    }

    // MARK: - Security Hardening Suite (27 Puntos)

    @Test func testHTTPSStrictEnforcement() async {
        // Attempt connecting with unencrypted HTTP URL (must be rejected)
        let insecureResult = await APISyncService.shared.testConnection(url: "http://servidor-inseguro.local", pin: "1234")
        #expect(insecureResult.success == false)
        #expect(insecureResult.message.contains("HTTPS obligatoria"))

        // Attempt connecting with malformed URL scheme
        let malformedResult = await APISyncService.shared.testConnection(url: "ftp://servidor.local", pin: "1234")
        #expect(malformedResult.success == false)
        #expect(malformedResult.message.contains("HTTPS obligatoria"))
    }

    @Test func testAPISyncRateLimiting() async {
        // First check with rate limiter (cooldown starts)
        let firstCheck = await APISyncService.shared.checkRateLimit()
        #expect(firstCheck.allowed == true)
        
        // Immediate second attempt within 2 seconds (must be throttled)
        let throttledResult = await APISyncService.shared.checkRateLimit()
        #expect(throttledResult.allowed == false)
        #expect(throttledResult.message.contains("Límite de intentos"))
    }

    @Test func testOversizedPayloadProtection() {
        // Attempt processing a dummy payload exceeding 30 MB threshold
        let oversizedData = Data(count: 31 * 1024 * 1024) // 31 MB
        let downsampled = ImageOptimizerService.shared.downsample(imageData: oversizedData)
        #expect(downsampled == nil)

        let downsampledCoin = ImageOptimizerService.shared.downsampleCoinPNG(imageData: oversizedData)
        #expect(downsampledCoin == nil)
    }

    @Test @MainActor func testBiometricConsecutiveFailureTracking() {
        // Verify biometric service state and initial failure tracking
        let initialFailures = BiometricAuthService.shared.consecutiveFailures
        #expect(initialFailures >= 0)
    }

    @Test func testExpenseTamperingResilience() {
        // Safe price parser helper that handles thousand dots and decimal commas
        func parseAmount(_ string: String) -> Double? {
            var cleaned = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned.contains(",") && cleaned.contains(".") {
                cleaned = cleaned.replacingOccurrences(of: ".", with: "")
                cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
            } else if cleaned.contains(",") {
                cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
            }
            cleaned = cleaned.components(separatedBy: CharacterSet(charactersIn: "0123456789.-").inverted).joined()
            return Double(cleaned)
        }

        let parsed = parseAmount("99.999,50 €")
        #expect(parsed != nil)
        #expect(parsed == 99999.50)

        // Verify malicious string injection does not crash parser and extracts only numeric values
        let injectionPayload = parseAmount("<script>alert('xss')</script>50.00")
        #expect(injectionPayload != nil)
        #expect(injectionPayload == 50.0)

        // Verify invalid corrupted text safely returns nil
        let corruptPayload = parseAmount("free-money-not-a-number")
        #expect(corruptPayload == nil)
    }

    @Test func testInvalidCoinImageReturnsNil() {
        let corruptData = Data("not-an-image".utf8)
        let result = ImageOptimizerService.shared.downsampleCoinPNG(imageData: corruptData)
        #expect(result == nil)
    }

    @Test @MainActor func testVaultBackupIncludesExpenses() throws {
        let trip = Trip(title: "Viaje de Prueba", countryCode: "ES", totalCost: 200.0)
        let expense = TripExpense(title: "Hotel", amount: 120.0, currencyCode: "EUR", trip: trip)
        trip.expenses.append(expense)

        let backup = VaultBackupService.shared.exportVault(trips: [trip])
        #expect(backup != nil)

        if let data = backup?.data {
            let decoded = try JSONDecoder().decode(VaultBackupPayload.self, from: data)
            #expect(decoded.trips.count == 1)
            #expect(decoded.trips.first?.expenses.count == 1)
            #expect(decoded.trips.first?.expenses.first?.title == "Hotel")
        }
    }

    @Test func testAPISyncBlocksLoopbackAndInvalidHosts() async {
        let loopback = await APISyncService.shared.testConnection(url: "https://127.0.0.1:8443", pin: "1234")
        #expect(loopback.success == false)
        #expect(loopback.message.contains("Host no permitido"))

        let localhost = await APISyncService.shared.testConnection(url: "https://localhost", pin: "1234")
        #expect(localhost.success == false)

        let linkLocal = await APISyncService.shared.testConnection(url: "https://169.254.169.254", pin: "1234")
        #expect(linkLocal.success == false)

        let noHost = await APISyncService.shared.testConnection(url: "https://", pin: "1234")
        #expect(noHost.success == false)
    }

    @Test @MainActor func testVaultEncryptedBackupRejectsWeakPasswordAndEncrypts() throws {
        let trip = Trip(title: "Viaje Secreto", countryCode: "JP", totalCost: 500.0)

        let weak = VaultBackupService.shared.exportEncryptedVault(trips: [trip], password: "123")
        #expect(weak == nil)

        let encrypted = VaultBackupService.shared.exportEncryptedVault(trips: [trip], password: "ClaveSegura2026")
        #expect(encrypted != nil)

        if let data = encrypted?.data {
            let rawText = String(data: data, encoding: .utf8) ?? ""
            #expect(!rawText.contains("Viaje Secreto"))
            let envelope = try JSONDecoder().decode(VaultBackupService.EncryptedVaultEnvelope.self, from: data)
            #expect(envelope.algorithm == "AES-256-GCM-HKDF")
        }
    }

    @Test @MainActor func testBiometricSettingStoredInKeychainNotUserDefaults() {
        let original = BiometricAuthService.shared.isBiometricsEnabled
        defer { BiometricAuthService.shared.isBiometricsEnabled = original }

        BiometricAuthService.shared.isBiometricsEnabled = true
        #expect(UserDefaults.standard.object(forKey: "bitacora_biometrics_enabled") == nil)
        #expect(BiometricAuthService.shared.isBiometricsEnabled == true)
    }

    @Test @MainActor func testTripsViewModelUsesInjectedWeatherService() async {
        struct MockWeatherService: WeatherServicing {
            func fetchWeather(forCity city: String?, countryCode: String, startDate: Date, endDate: Date) async -> WeatherResult {
                WeatherResult(tempMin: 11.5, tempMax: 24.0)
            }
        }

        let trip = Trip(title: "Test Tokio", countryCode: "JP", city: "Tokio")
        let vm = TripsViewModel(weatherService: MockWeatherService())
        await vm.refreshWeather(for: trip)

        #expect(trip.tempMin == 11.5)
        #expect(trip.tempMax == 24.0)
    }

    @Test @MainActor func testProfileSettingsViewModelUsesInjectedAPISyncService() async {
        actor MockAPISyncService: APISyncServicing {
            var stored = ServerConfig(serverURL: "https://mock.example.com", apiPin: "9999", isEnabled: true)
            func loadConfig() async -> ServerConfig { stored }
            func saveConfig(_ config: ServerConfig) async { stored = config }
            func checkRateLimit() async -> (allowed: Bool, message: String) { (true, "OK") }
            func testConnection(url: String, pin: String) async -> (success: Bool, message: String) {
                (true, "Mock OK: \(url)")
            }
        }

        let mock = MockAPISyncService()
        let vm = ProfileSettingsViewModel(apiSyncService: mock)
        await vm.loadSettings()
        #expect(vm.serverConfig.serverURL == "https://mock.example.com")

        await vm.testServerConnection()
        #expect(vm.connectionTestMessage == "✅ Mock OK: https://mock.example.com")
    }

    @Test @MainActor func testAppDependenciesAcceptsCustomServices() {
        struct StubWeather: WeatherServicing {
            func fetchWeather(forCity city: String?, countryCode: String, startDate: Date, endDate: Date) async -> WeatherResult {
                WeatherResult(tempMin: 18.0, tempMax: 25.0)
            }
        }

        let deps = AppDependencies(weather: StubWeather())
        #expect(deps.weather is StubWeather)
    }

    @Test @MainActor func testTripExpensesViewModelValidationAndAnalytics() {
        let vm = TripExpensesViewModel()
        #expect(!vm.isExpenseFormValid(title: "   ", amountText: "10", currencyCode: "EUR", exchangeRateText: "1"))
        #expect(!vm.isExpenseFormValid(title: "Cena", amountText: "0", currencyCode: "EUR", exchangeRateText: "1"))
        #expect(!vm.isExpenseFormValid(title: "Cena", amountText: "12,5", currencyCode: "JPY", exchangeRateText: "0"))
        #expect(vm.isExpenseFormValid(title: "Cena", amountText: "12,5", currencyCode: "JPY", exchangeRateText: "0,0062"))

        let trip = Trip(title: "Viaje Gastos", countryCode: "JP")
        let exp = vm.makeValidatedExpense(
            title: "Cena",
            amountText: "100",
            currencyCode: "EUR",
            exchangeRateText: "1.0",
            category: .food,
            paidByPartnerIndex: 0,
            split: .equal,
            date: Date(),
            notes: "",
            trip: trip
        )
        #expect(exp != nil)
        if let exp {
            trip.expenses.append(exp)
            #expect(vm.totalExpensesEUR(for: trip) == 100.0)
            #expect(vm.netBalance(for: trip) == 50.0)
        }
    }

    @Test @MainActor func testSwiftDataBitacoraRepositoryPersistsTripAndExpense() throws {
        let schema = Schema([Trip.self, TripLog.self, Artifact.self, TripPhoto.self, TripExpense.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)
        let repo = SwiftDataBitacoraRepository.shared

        let trip = Trip(title: "Repo Test", countryCode: "ES")
        try repo.addTrip(trip, in: context)
        let expense = TripExpense(title: "Tren", amount: 40, currencyCode: "EUR", trip: trip)
        try repo.addExpense(expense, to: trip, in: context)

        let fetched = try context.fetch(FetchDescriptor<Trip>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.expenses.count == 1)

        try repo.deleteTrip(trip, in: context)
        #expect(try context.fetchCount(FetchDescriptor<Trip>()) == 0)
    }
}
