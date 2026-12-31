import Foundation

/// One-shot home readings never feed the live tracking or activity history.
struct HomeReadings: Equatable {
    private(set) var fix: Fix?
    private(set) var elevation: Double?
    private var elevationTime: Date?
    private(set) var locationStale = false
    private(set) var elevationStale = false

    mutating func update(at now: Date, with candidate: Fix? = nil) {
        if let candidate, candidate.isCurrent(at: now), candidate.time > (fix?.time ?? .distantPast) {
            fix = candidate
            if let altitude = candidate.altitude, altitude.isFinite {
                elevation = altitude
                elevationTime = candidate.time
            }
        }
        locationStale = fix.map { now.timeIntervalSince($0.time) >= 30 } ?? false
        elevationStale = elevationTime.map { now.timeIntervalSince($0) >= 30 } ?? false
    }
}
