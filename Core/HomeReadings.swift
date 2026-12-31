import Foundation

/// One-shot home readings never feed the live tracking or activity history.
struct HomeReadings: Equatable {
    private(set) var fix: Fix?
    private(set) var elevation: Double?
    private var elevationTime: Date?
    private(set) var locationStale = false
    private(set) var elevationStale = false

    // Core Location supplies estimated horizontal accuracy, not radio signal power.
    enum Signal: Int {
        case unavailable = 0, poor, fair, good
    }

    var signal: Signal {
        guard let fix, !locationStale else { return .unavailable }
        switch fix.accuracy {
        case ...10: return .good
        case ...25: return .fair
        default: return .poor
        }
    }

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

enum ReadingAge: Equatable {
    case seconds(Int), minutes(Int), hours(Int)

    init(since timestamp: Date, at now: Date) {
        // The GPS timestamp can be slightly ahead of the device clock.
        let seconds = max(0, Int(now.timeIntervalSince(timestamp)))
        switch seconds {
        case 0..<60: self = .seconds(seconds)
        case 60..<3600: self = .minutes(seconds / 60)
        default: self = .hours(seconds / 3600)
        }
    }
}
