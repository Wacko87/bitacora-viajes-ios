import Foundation
import SwiftData

@MainActor
public protocol BitacoraPersisting: Sendable {
    func addTrip(_ trip: Trip, in context: ModelContext) throws
    func deleteTrip(_ trip: Trip, in context: ModelContext) throws
    func addExpense(_ expense: TripExpense, to trip: Trip, in context: ModelContext) throws
    func deleteExpense(_ expense: TripExpense, in context: ModelContext) throws
    func addArtifact(_ artifact: Artifact, to trip: Trip?, in context: ModelContext) throws
    func deleteArtifact(_ artifact: Artifact, in context: ModelContext) throws
    func addLog(_ log: TripLog, to trip: Trip, in context: ModelContext) throws
}

@MainActor
public final class SwiftDataBitacoraRepository: BitacoraPersisting, Sendable {
    public static let shared = SwiftDataBitacoraRepository()

    private init() {}

    public func addTrip(_ trip: Trip, in context: ModelContext) throws {
        context.insert(trip)
        try context.save()
    }

    public func deleteTrip(_ trip: Trip, in context: ModelContext) throws {
        context.delete(trip)
        try context.save()
    }

    public func addExpense(_ expense: TripExpense, to trip: Trip, in context: ModelContext) throws {
        trip.expenses.append(expense)
        context.insert(expense)
        try context.save()
    }

    public func deleteExpense(_ expense: TripExpense, in context: ModelContext) throws {
        context.delete(expense)
        try context.save()
    }

    public func addArtifact(_ artifact: Artifact, to trip: Trip?, in context: ModelContext) throws {
        context.insert(artifact)
        if let trip {
            trip.artifacts.append(artifact)
        }
        try context.save()
    }

    public func deleteArtifact(_ artifact: Artifact, in context: ModelContext) throws {
        context.delete(artifact)
        try context.save()
    }

    public func addLog(_ log: TripLog, to trip: Trip, in context: ModelContext) throws {
        trip.logs.append(log)
        context.insert(log)
        try context.save()
    }
}
