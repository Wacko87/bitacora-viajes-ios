import Foundation
import SwiftUI
import UIKit

@MainActor
public protocol BiometricAuthServicing: AnyObject, Sendable {
    var isLockedOut: Bool { get }
    var remainingLockoutSeconds: Int { get }
    var isBiometricsEnabled: Bool { get set }
    var isBiometricsAvailable: Bool { get }
    var biometricTypeString: String { get }
    var biometricSystemImage: String { get }
    func authenticate() async -> Bool
}

public protocol WeatherServicing: Sendable {
    func fetchWeather(forCity city: String?, countryCode: String, startDate: Date, endDate: Date) async -> WeatherResult
}

public protocol APISyncServicing: Sendable {
    func loadConfig() async -> ServerConfig
    func saveConfig(_ config: ServerConfig) async
    func checkRateLimit() async -> (allowed: Bool, message: String)
    func testConnection(url: String, pin: String) async -> (success: Bool, message: String)
}

@MainActor
public protocol VaultBackupServicing: AnyObject, Sendable {
    func exportVault(trips: [Trip]) -> BackupJSONFile?
    func exportEncryptedVault(trips: [Trip], password: String) -> BackupJSONFile?
}

@MainActor
public protocol PDFExportServicing: AnyObject, Sendable {
    func generateTripBook(trip: Trip, partner1: PartnerProfile, partner2: PartnerProfile) -> Data
}

public protocol ImageCaching: Sendable {
    func image(for data: Data?, cacheKey: String?) -> UIImage?
}

public extension ImageCaching {
    func image(for data: Data?) -> UIImage? {
        image(for: data, cacheKey: nil)
    }
}

public protocol ImageOptimizing: Sendable {
    func downsample(imageData: Data, maxDimension: CGFloat, compressionQuality: CGFloat) -> Data?
    func downsampleCoinPNG(imageData: Data, maxDimension: CGFloat) -> Data?
}

public extension ImageOptimizing {
    func downsample(imageData: Data, maxDimension: CGFloat = 1920, compressionQuality: CGFloat = 0.85) -> Data? {
        downsample(imageData: imageData, maxDimension: maxDimension, compressionQuality: compressionQuality)
    }

    func downsampleCoinPNG(imageData: Data, maxDimension: CGFloat = 600) -> Data? {
        downsampleCoinPNG(imageData: imageData, maxDimension: maxDimension)
    }
}

public protocol CoinScanning: Sendable {
    func isolateCircularCoin(from image: UIImage) -> UIImage?
    func enhanceNumismaticRelief(image: UIImage) -> UIImage?
}

public protocol TripLiveActivityManaging: Sendable {
    var isActivityActive: Bool { get }
    func startActivity(
        title: String,
        countryCode: String,
        city: String?,
        durationInDays: Int,
        logsCount: Int,
        latestLogTitle: String?
    ) async
    func updateActivity(
        title: String,
        countryCode: String,
        city: String?,
        dayNumber: Int,
        totalDays: Int,
        logsCount: Int,
        latestLogTitle: String?
    ) async
    func endAllActivities() async
}

@MainActor
public protocol HapticFeedbacking: AnyObject, Sendable {
    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle)
    func coinFlip()
    func notification(_ type: UINotificationFeedbackGenerator.FeedbackType)
}

public extension HapticFeedbacking {
    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        impact(style)
    }
}

public protocol KeychainServicing: Sendable {
    func save(key: String, data: Data) -> Bool
    func save(key: String, string: String) -> Bool
    func loadData(key: String) -> Data?
    func loadString(key: String) -> String?
    func delete(key: String) -> Bool
}

extension BiometricAuthService: BiometricAuthServicing {}
extension WeatherService: WeatherServicing {}
extension APISyncService: APISyncServicing {}
extension VaultBackupService: VaultBackupServicing {}
extension PDFExportService: PDFExportServicing {}
extension ImageCache: ImageCaching {}
extension ImageOptimizerService: ImageOptimizing {}
extension CoinScannerService: CoinScanning {}
extension TripLiveActivityManager: TripLiveActivityManaging {}
extension HapticManager: HapticFeedbacking {}
extension KeychainService: KeychainServicing {}

@MainActor
public struct AppDependencies: Sendable {
    public let biometricAuth: any BiometricAuthServicing
    public let weather: any WeatherServicing
    public let apiSync: any APISyncServicing
    public let vaultBackup: any VaultBackupServicing
    public let pdfExport: any PDFExportServicing
    public let imageCache: any ImageCaching
    public let imageOptimizer: any ImageOptimizing
    public let coinScanner: any CoinScanning
    public let liveActivity: any TripLiveActivityManaging
    public let haptics: any HapticFeedbacking
    public let keychain: any KeychainServicing
    public let repository: any BitacoraPersisting

    public init(
        biometricAuth: any BiometricAuthServicing = BiometricAuthService.shared,
        weather: any WeatherServicing = WeatherService.shared,
        apiSync: any APISyncServicing = APISyncService.shared,
        vaultBackup: any VaultBackupServicing = VaultBackupService.shared,
        pdfExport: any PDFExportServicing = PDFExportService.shared,
        imageCache: any ImageCaching = ImageCache.shared,
        imageOptimizer: any ImageOptimizing = ImageOptimizerService.shared,
        coinScanner: any CoinScanning = CoinScannerService.shared,
        liveActivity: any TripLiveActivityManaging = TripLiveActivityManager.shared,
        haptics: any HapticFeedbacking = HapticManager.shared,
        keychain: any KeychainServicing = KeychainService.shared,
        repository: any BitacoraPersisting = SwiftDataBitacoraRepository.shared
    ) {
        self.biometricAuth = biometricAuth
        self.weather = weather
        self.apiSync = apiSync
        self.vaultBackup = vaultBackup
        self.pdfExport = pdfExport
        self.imageCache = imageCache
        self.imageOptimizer = imageOptimizer
        self.coinScanner = coinScanner
        self.liveActivity = liveActivity
        self.haptics = haptics
        self.keychain = keychain
        self.repository = repository
    }

    public static let live = AppDependencies()
}

private struct AppDependenciesKey: EnvironmentKey {
    static let defaultValue: AppDependencies? = nil
}

public extension EnvironmentValues {
    @MainActor
    var dependencies: AppDependencies {
        get { self[AppDependenciesKey.self] ?? .live }
        set { self[AppDependenciesKey.self] = newValue }
    }
}
