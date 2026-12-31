import Foundation

struct Fix: Equatable {
    let time: Date
    let latitude: Double
    let longitude: Double
    let accuracy: Double
    let altitude: Double?
    let verticalAccuracy: Double?
    let speed: Double? // m/s

    var point: Point { Point(latitude: latitude, longitude: longitude) }

    func isCurrent(at now: Date) -> Bool {
        (-2...10).contains(now.timeIntervalSince(time))
            && (-90...90).contains(latitude) && (-180...180).contains(longitude)
            && accuracy >= 0 && accuracy.isFinite
    }

    var quality: String {
        switch accuracy {
        case ...5: return "Excellent"
        case ...10: return "Good"
        case ...25: return "Fair"
        default: return "Poor"
        }
    }
}

enum PisteStatus: Equatable {
    case onPiste(String?), offPiste, uncertain
}

enum Activity: Equatable {
    case unknown, stationary, skiing(PisteStatus), lift(String?)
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
        guard fix.isCurrent(at: now) else { return }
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

        if ascending {
            let matches = matchingRoutes(in: resort, kind: .lift, tolerance: 12 + min(12, error))
            return matches.isEmpty ? .unknown : .lift(routeName(matches, accuracy: error))
        }

        // A descent doesn't require a route match. Avoid inferring skiing on distant roads.
        guard resort.covers(last.point) else { return .unknown }
        return .skiing(pisteStatus(in: resort, accuracy: error))
    }

    private func pisteStatus(in resort: Resort, accuracy: Double) -> PisteStatus {
        // The extract has centerlines, not surveyed edges. Check the last three fixes
        // against any run, so a transition between connected segments stays on piste.
        let halfWidth = 26.0
        let runs = resort.routes.filter { $0.kind == .run }
        let recent = window.suffix(3).map { fix in
            let distance = runs.lazy.map { $0.project(fix.point).offset }.min() ?? .infinity
            return (distance: distance, error: fix.accuracy)
        }
        if recent.allSatisfy({ $0.distance - $0.error > halfWidth }) { return .offPiste }
        guard recent.allSatisfy({ $0.distance + $0.error <= halfWidth }) else { return .uncertain }

        // Require longer evidence for a specific name than for being on a piste.
        let matches = matchingRoutes(in: resort, kind: .run, tolerance: halfWidth + min(12, accuracy))
        return .onPiste(routeName(matches, accuracy: accuracy))
    }

    private typealias Match = (name: String, score: Double)

    private func matchingRoutes(in resort: Resort, kind: Route.Kind, tolerance: Double) -> [Match] {
        guard let first = window.first, let last = window.last else { return [] }
        let displacement = first.point.distance(to: last.point)
        var matches: [Match] = []
        for route in resort.routes where route.kind == kind {
            let end = route.project(last.point)
            guard end.offset <= tolerance else { continue }
            let start = route.project(first.point)
            guard end.progress - start.progress >= displacement * 0.6 else { continue }
            let offsets = window.map { route.project($0.point).offset }
            guard offsets.filter({ $0 <= tolerance }).count * 4 >= window.count * 3 else { continue }
            matches.append((route.name, offsets.reduce(0, +) / Double(offsets.count)))
        }
        return matches.sorted { $0.score < $1.score }
    }

    private func routeName(_ matches: [Match], accuracy: Double) -> String? {
        guard let best = matches.first, !best.name.isEmpty,
              !matches.dropFirst().contains(where: {
                  $0.name != best.name && $0.score - best.score < accuracy
              }) else { return nil }
        return best.name
    }
}
