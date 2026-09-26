import Foundation
import HealthKit
import SwiftData

/// Read-only bridge to Apple Health for body weight.
///
/// The app never writes to Health. Everything degrades gracefully: on a device
/// or simulator where Health is unavailable, or when the user declines, the app
/// stays fully usable with manual entries.
@MainActor
@Observable
final class HealthKitService {

    enum Status: Equatable {
        case unknown
        case unavailable
        case denied
        case authorised

        var label: String {
            switch self {
            case .unknown: "NOT LINKED"
            case .unavailable: "UNAVAILABLE"
            case .denied: "NO ACCESS"
            case .authorised: "LINKED"
            }
        }
    }

    private(set) var status: Status = .unknown
    private(set) var lastSync: Date?
    private(set) var lastError: String?
    private(set) var isSyncing = false

    private let store = HKHealthStore()
    private var bodyMass: HKQuantityType { HKQuantityType(.bodyMass) }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Asks for read access to `bodyMass`.
    ///
    /// HealthKit deliberately never reveals whether *read* access was granted,
    /// so a successful request only means the sheet was handled; whether data
    /// actually arrives is discovered by querying.
    func requestAuthorization() async {
        guard isAvailable else {
            status = .unavailable
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: [bodyMass])
            status = .authorised
            lastError = nil
        } catch {
            status = .denied
            lastError = error.localizedDescription
        }
    }

    /// Whether authorization has already been requested at some point.
    ///
    /// HealthKit will not tell us whether *read* access was granted, but it will
    /// tell us whether asking would show a prompt. That is enough to keep the
    /// app from throwing a permission sheet at the user the instant it opens.
    func hasAlreadyBeenAsked() async -> Bool {
        guard isAvailable else { return false }
        let status = try? await store.statusForAuthorizationRequest(toShare: [], read: [bodyMass])
        return status == .unnecessary
    }

    /// Imports every body-mass sample newer than `since` into the store.
    ///
    /// - Parameter since: Pass `nil` on first launch to pull the full history.
    /// - Returns: How many new entries were inserted.
    /// - Parameter promptIfNeeded: when `false`, returns without importing
    ///   rather than showing the permission sheet. Used on launch.
    @discardableResult
    func importWeights(
        since: Date?,
        into context: ModelContext,
        promptIfNeeded: Bool = true
    ) async -> Int {
        guard isAvailable else {
            status = .unavailable
            return 0
        }
        if status == .unknown {
            // `||` would short-circuit into an autoclosure, which cannot await.
            if !promptIfNeeded {
                let alreadyAsked = await hasAlreadyBeenAsked()
                guard alreadyAsked else { return 0 }
            }
            await requestAuthorization()
        }
        guard status == .authorised else { return 0 }

        isSyncing = true
        defer { isSyncing = false }

        do {
            let samples = try await fetchBodyMassSamples(since: since)
            let inserted = merge(samples, into: context)
            lastSync = .now
            lastError = nil
            return inserted
        } catch {
            lastError = error.localizedDescription
            return 0
        }
    }

    // MARK: - Querying

    private func fetchBodyMassSamples(since: Date?) async throws -> [HKQuantitySample] {
        let predicate = since.map {
            HKQuery.predicateForSamples(withStart: $0, end: nil, options: .strictStartDate)
        }
        let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: bodyMass,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: sort
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: samples as? [HKQuantitySample] ?? [])
                }
            }
            store.execute(query)
        }
    }

    /// Inserts samples the store hasn't seen, keyed on the HealthKit UUID.
    private func merge(_ samples: [HKQuantitySample], into context: ModelContext) -> Int {
        let existing = (try? context.fetch(FetchDescriptor<WeightEntry>())) ?? []
        var knownIdentifiers = Set(existing.compactMap(\.healthKitIdentifier))

        var inserted = 0
        for sample in samples {
            let identifier = sample.uuid.uuidString
            guard !knownIdentifiers.contains(identifier) else { continue }

            let kilograms = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
            context.insert(
                WeightEntry(
                    date: sample.startDate,
                    kilograms: kilograms,
                    source: .appleHealth,
                    healthKitIdentifier: identifier
                )
            )
            knownIdentifiers.insert(identifier)
            inserted += 1
        }

        if inserted > 0 { try? context.save() }
        return inserted
    }
}
