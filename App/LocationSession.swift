import CoreLocation
import SwiftUI

/// Only the readings panel subscribes to routine home updates.
final class HomeGPS: ObservableObject {
    @Published private(set) var readings = HomeReadings()

    func update(at now: Date, with candidate: Fix? = nil) {
        var next = readings
        next.update(at: now, with: candidate)
        if next != readings { readings = next }
    }

    func clear() { readings = HomeReadings() }
}

/// Created by SwiftUI on the main thread, which also delivers manager callbacks.
final class LocationSession: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var foreground = false
    private var nextHomeRequest: Date?
    let home = HomeGPS()
    @Published private(set) var tracker = ActivityTracker()
    @Published private(set) var isTracking = false
    @Published private(set) var denied = false
    @Published private(set) var issue: LocalizedStringKey?
    let resort: Resort?

    override init() {
        resort = Bundle.main.url(forResource: "Wanlong", withExtension: "geojson")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? Resort(data: $0) }
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.distanceFilter = kCLDistanceFilterNone
    }

    func setForeground(_ active: Bool) {
        foreground = active
        if !active {
            manager.stopUpdatingLocation()
            nextHomeRequest = nil
            home.clear()
            tracker = ActivityTracker()
        } else {
            configure()
        }
    }

    func setTracking(_ active: Bool) {
        guard isTracking != active else { return }
        manager.stopUpdatingLocation()
        if active {
            home.clear()
        } else {
            home.update(at: Date(), with: tracker.latest)
        }
        isTracking = active
        tracker = ActivityTracker()
        configure()
    }

    private func configure() {
        guard foreground else { return }
        nextHomeRequest = nil
        let status = manager.authorizationStatus
        denied = status == .denied || status == .restricted
        issue = nil
        switch status {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            if isTracking {
                manager.desiredAccuracy = kCLLocationAccuracyBest
                manager.startUpdatingLocation()
            } else {
                // Home only requests a fix for the GPS card. Exit stops continuous updates.
                manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
                requestHomeFix(at: Date())
            }
        default:
            manager.stopUpdatingLocation()
            home.clear()
            tracker = ActivityTracker()
        }
    }

    private func requestHomeFix(at now: Date) {
        // Pace retries by request time, even if the last successful fix is much older.
        nextHomeRequest = now.addingTimeInterval(10)
        manager.requestLocation()
    }

    func tick() {
        guard foreground else { return }
        let now = Date()
        if isTracking {
            tracker.expire(at: now)
        } else if let nextHomeRequest {
            home.update(at: now)
            if now >= nextHomeRequest { requestHomeFix(at: now) }
        }
    }

    func refresh() { configure() }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        configure()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard foreground, !denied, let resort else { return }
        let now = Date()
        for location in locations {
            let fix = Fix(time: location.timestamp,
                          latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
                          accuracy: location.horizontalAccuracy,
                          altitude: location.verticalAccuracy >= 0 ? location.altitude : nil,
                          verticalAccuracy: location.verticalAccuracy >= 0 ? location.verticalAccuracy : nil,
                          speed: location.speed >= 0 ? location.speed : nil)
            if isTracking {
                tracker.receive(fix, at: now, resort: resort)
            } else {
                home.update(at: now, with: fix)
            }
        }
        if (isTracking ? tracker.latest : home.readings.fix) == nil {
            issue = "Waiting for a fresh fix"
        } else if issue != nil {
            issue = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied {
            denied = true
            nextHomeRequest = nil
            home.clear()
            tracker = ActivityTracker()
            manager.stopUpdatingLocation()
        } else if isTracking || home.readings.fix == nil {
            issue = "GPS unavailable"
        }
    }
}

extension Fix {
    var latitudeText: String { String(format: "%.5f° %@", abs(latitude), latitude < 0 ? "S" : "N") }
    var longitudeText: String { String(format: "%.5f° %@", abs(longitude), longitude < 0 ? "W" : "E") }
    var elevationText: String { altitude.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—" }
    var speedText: String { speed.map { String(format: "%.1f", $0 * 3.6) } ?? "—" }
}
