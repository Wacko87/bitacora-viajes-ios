import Foundation
import SwiftData
import SwiftUI
import CryptoKit

public struct VaultBackupPayload: Codable, Sendable {
    public struct ExportedExpense: Codable, Sendable {
        public let id: String
        public let title: String
        public let amount: Double
        public let currencyCode: String
        public let exchangeRateToEUR: Double
        public let category: String
        public let paidByPartnerIndex: Int
        public let split: String
        public let date: String
        public let notes: String?
    }

    public struct ExportedTrip: Codable, Sendable {
        public let id: String
        public let title: String
        public let countryCode: String
        public let city: String?
        public let startDate: String
        public let endDate: String
        public let status: String
        public let summary: String?
        public let totalCost: Double?
        public let costCurrency: String?
        public let logs: [ExportedLog]
        public let artifacts: [ExportedArtifact]
        public let expenses: [ExportedExpense]
    }

    public struct ExportedLog: Codable, Sendable {
        public let id: String
        public let dayNumber: Int?
        public let logDate: String
        public let title: String?
        public let notesPartner1: String?
        public let notesPartner2: String?
    }

    public struct ExportedArtifact: Codable, Sendable {
        public let id: String
        public let category: String
        public let title: String
        public let denomination: String?
        public let currencyCode: String?
        public let year: Int?
        public let story: String?
        public let countryCode: String?
    }

    public let exportedAt: String
    public let appVersion: String
    public let trips: [ExportedTrip]
}

public struct BackupJSONFile: Transferable {
    public let data: Data
    public let filename: String

    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { file in
            file.data
        }
        .suggestedFileName { file in
            file.filename
        }
    }
}

@MainActor
public final class VaultBackupService: Sendable {
    public static let shared = VaultBackupService()

    private init() {}

    public func exportVault(trips: [Trip]) -> BackupJSONFile? {
        let formatter = ISO8601DateFormatter()

        let exportedTrips = trips.map { trip in
            let logs = trip.logs.map { log in
                VaultBackupPayload.ExportedLog(
                    id: log.id.uuidString,
                    dayNumber: log.dayNumber,
                    logDate: formatter.string(from: log.logDate),
                    title: log.title,
                    notesPartner1: log.notesPartner1,
                    notesPartner2: log.notesPartner2
                )
            }

            let artifacts = trip.artifacts.map { art in
                VaultBackupPayload.ExportedArtifact(
                    id: art.id.uuidString,
                    category: art.categoryRaw,
                    title: art.title,
                    denomination: art.denomination,
                    currencyCode: art.currencyCode,
                    year: art.year,
                    story: art.story,
                    countryCode: art.countryCode
                )
            }

            let expenses = trip.expenses.map { exp in
                VaultBackupPayload.ExportedExpense(
                    id: exp.id.uuidString,
                    title: exp.title,
                    amount: exp.amount,
                    currencyCode: exp.currencyCode,
                    exchangeRateToEUR: exp.exchangeRateToEUR,
                    category: exp.categoryRaw,
                    paidByPartnerIndex: exp.paidByPartnerIndex,
                    split: exp.splitRaw,
                    date: formatter.string(from: exp.date),
                    notes: exp.notes
                )
            }

            return VaultBackupPayload.ExportedTrip(
                id: trip.id.uuidString,
                title: trip.title,
                countryCode: trip.countryCode,
                city: trip.city,
                startDate: formatter.string(from: trip.startDate),
                endDate: formatter.string(from: trip.endDate),
                status: trip.statusRaw,
                summary: trip.summary,
                totalCost: trip.totalCost,
                costCurrency: trip.costCurrency,
                logs: logs,
                artifacts: artifacts,
                expenses: expenses
            )
        }

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.2"
        let payload = VaultBackupPayload(
            exportedAt: formatter.string(from: Date()),
            appVersion: appVersion,
            trips: exportedTrips
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(payload) else { return nil }

        let dateStr = Date().formatted(date: .numeric, time: .omitted).replacingOccurrences(of: "/", with: "-")
        return BackupJSONFile(data: data, filename: "BitacoraViajes_Backup_\(dateStr).json")
    }

    public struct EncryptedVaultEnvelope: Codable, Sendable {
        public let algorithm: String
        public let saltBase64: String
        public let combinedBase64: String
    }

    /// Exports an AES-GCM encrypted backup protected by a user-supplied password.
    public func exportEncryptedVault(trips: [Trip], password: String) -> BackupJSONFile? {
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPassword.count >= 6, let plainFile = exportVault(trips: trips) else {
            return nil
        }

        var saltBytes = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes) == errSecSuccess else {
            return nil
        }
        let salt = Data(saltBytes)
        let key = deriveKey(password: trimmedPassword, salt: salt)

        guard let sealedBox = try? AES.GCM.seal(plainFile.data, using: key),
              let combined = sealedBox.combined else {
            return nil
        }

        let envelope = EncryptedVaultEnvelope(
            algorithm: "AES-256-GCM-HKDF",
            saltBase64: salt.base64EncodedString(),
            combinedBase64: combined.base64EncodedString()
        )
        guard let encoded = try? JSONEncoder().encode(envelope) else { return nil }

        let dateStr = Date().formatted(date: .numeric, time: .omitted).replacingOccurrences(of: "/", with: "-")
        return BackupJSONFile(data: encoded, filename: "BitacoraViajes_Backup_Cifrado_\(dateStr).json")
    }

    private func deriveKey(password: String, salt: Data) -> SymmetricKey {
        let inputKey = SymmetricKey(data: Data(password.utf8))
        return HKDF<SHA256>.deriveKey(
            inputKeyMaterial: inputKey,
            salt: salt,
            info: Data("com.bitacoraviajes.vault-backup.v1".utf8),
            outputByteCount: 32
        )
    }
}
