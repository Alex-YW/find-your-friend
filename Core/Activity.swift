import Foundation

struct Fix {
    let time: Date
    let latitude: Double
    let longitude: Double
    let accuracy: Double
    let altitude: Double?
    let verticalAccuracy: Double?
    let speed: Double? // m/s

    var point: Point { Point(latitude: latitude, longitude: longitude) }
    var quality: String {
        switch accuracy {
        case ...5: return "Excellent"
        case ...10: return "Good"
        case ...25: return "Fair"
        default: return "Poor"
        }
    }
}

enum Activity: Equatable {
    case unknown, stationary, skiing(String?), lift(String?)
}

/// GPS and map only. Distances and speeds are in metres and seconds.
struct ActivityTracker {
    private(set) var latest: Fix?
    private(set) var activity = Activity.unknown
    private var window: [Fix] = []

    mutating func expire(at now: Date) {
        if let latest, now.timeIntervalSince(latest.time) > 10 {
            self = ActivityTracker()
        }
    }

    mutating func receive(_ fix: Fix, at now: Date, resort: Resort) {
        expire(at: now)
        guard (-2...10).contains(now.timeIntervalSince(fix.time)),
              (-90...90).contains(fix.latitude), (-180...180).contains(fix.longitude),
              fix.accuracy >= 0, fix.accuracy.isFinite else { return }
        if let latest, fix.time <= latest.time { return }
        if let last = window.last {
            let elapsed = fix.time.timeIntervalSince(last.time)
            if elapsed > 10 {
                window.removeAll()
            } else if fix.accuracy <= 25 &&
                        last.point.distance(to: fix.point) > 50 * elapsed + last.accuracy + fix.accuracy {
                return // One implausible jump must not move either the dot or the trend.
            }
        }
        latest = fix
        guard fix.accuracy <= 25 else {
            activity = .unknown
            window.removeAll()
            return
        }
        window.append(fix)
        window.removeAll { fix.time.timeIntervalSince($0.time) > 15 }
        activity = classify(resort)
    }

    private func classify(_ resort: Resort) -> Activity {
        guard let first = window.first, let last = window.last, window.count >= 4 else { return .unknown }
        let duration = last.time.timeIntervalSince(first.time)
        guard duration >= 8 else { return .unknown }

        let displacement = first.point.distance(to: last.point)
        let error = max(last.accuracy, first.accuracy)
        let speeds = window.compactMap(\.speed).filter { $0 >= 0 }.sorted()
        if error <= 15, window.allSatisfy({ $0.point.distance(to: first.point) <= max(error, 7) }),
           speeds.isEmpty || speeds[speeds.count / 2] < 0.9 {
            return .stationary
        }
        guard displacement > max(15, 2 * error),
              let a = first.altitude, let b = last.altitude,
              let va = first.verticalAccuracy, let vb = last.verticalAccuracy,
              (0...15).contains(va), (0...15).contains(vb) else { return .unknown }

        let height = b - a
        let pace = displacement / duration
        guard abs(height) >= max(4, 0.65 * hypot(va, vb)) else { return .unknown }
        let ascending = height > 0
        guard ascending ? (1.2...8).contains(pace) : (2...45).contains(pace) else { return .unknown }

        // Check progress along the entire path, not just proximity at the latest fix.
        let kind: Route.Kind = ascending ? .lift : .run
        var matches: [(name: String, score: Double)] = []
        for route in resort.routes where route.kind == kind {
            let end = route.project(last.point)
            let tolerance = (ascending ? 12.0 : 26.0) + min(12, error)
            guard end.offset <= tolerance else { continue }
            let start = route.project(first.point)
            guard end.progress - start.progress >= displacement * 0.6 else { continue }
            let offsets = window.map { route.project($0.point).offset }
            guard offsets.filter({ $0 <= tolerance }).count * 4 >= window.count * 3 else { continue }
            matches.append((route.name, offsets.reduce(0, +) / Double(offsets.count)))
        }
        matches.sort { $0.score < $1.score }
        var name: String?
        if let best = matches.first, !best.name.isEmpty,
           !matches.dropFirst().contains(where: { $0.name != best.name && $0.score - best.score < error }) {
            name = best.name
        }
        if ascending { return matches.isEmpty ? .unknown : .lift(name) }
        // A descent can cross a lift between mapped runs. Never use lift proximity alone.
        if !matches.isEmpty { return .skiing(name) }
        let nearLift = resort.routes.contains {
            $0.kind == .lift && $0.project(last.point).offset <= 22
                && $0.project(first.point).offset <= 22
        }
        return nearLift && pace > 4 ? .skiing(nil) : .unknown
    }
}
