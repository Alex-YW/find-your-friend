import XCTest
@testable import SkiCore

final class HomeReadingsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    private func sample(_ seconds: TimeInterval, accuracy: Double = 5, altitude: Double? = 1664) -> Fix {
        Fix(time: start.addingTimeInterval(seconds), latitude: 40.9655,
            longitude: 115.3839 + seconds * 0.00001, accuracy: accuracy,
            altitude: altitude, verticalAccuracy: altitude == nil ? nil : 4, speed: nil)
    }

    func testSignalFollowsAccuracyAndGoesGrayUntilAFreshFix() {
        var home = HomeReadings()
        XCTAssertEqual(home.signal, .unavailable)
        let cases: [(Double, HomeReadings.Signal)] = [
            (10, .good), (10.1, .fair), (25, .fair), (25.1, .poor), (4, .good)
        ]
        for (index, item) in cases.enumerated() {
            let fix = sample(Double(index), accuracy: item.0)
            home.update(at: fix.time, with: fix)
            XCTAssertEqual(home.signal, item.1)
        }
        home.update(at: start.addingTimeInterval(34))
        XCTAssertEqual(home.signal, .unavailable)
        XCTAssertEqual(home.fix?.accuracy, 4)
        let next = sample(35)
        home.update(at: next.time, with: next)
        XCTAssertEqual(home.signal, .good)
    }

    func testAgeCountsWholeUnitsAndNeverShowsAFutureTime() {
        func age(_ elapsed: TimeInterval) -> ReadingAge {
            ReadingAge(since: start, at: start.addingTimeInterval(elapsed))
        }
        XCTAssertEqual(age(-2), .seconds(0))
        XCTAssertEqual(age(5.9), .seconds(5))
        XCTAssertEqual(age(59.9), .seconds(59))
        XCTAssertEqual(age(60), .minutes(1))
        XCTAssertEqual(age(3599), .minutes(59))
        XCTAssertEqual(age(3600), .hours(1))
    }

    func testRefreshDoesNotClearReadingsOrKeepLiveTrackerAlive() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Resources/Wanlong.geojson")
        let resort = try Resort(data: Data(contentsOf: file))
        var home = HomeReadings()
        var live = ActivityTracker()
        let initial = sample(0)
        home.update(at: start, with: initial)
        live.receive(initial, at: start, resort: resort)
        let before = home
        for second in 1...29 {
            let now = start.addingTimeInterval(Double(second))
            home.update(at: now)
            live.expire(at: now)
            XCTAssertEqual(home, before)
        }
        XCTAssertNil(live.latest)
        home.update(at: start.addingTimeInterval(30))
        XCTAssertEqual(home.fix, initial)
        XCTAssertTrue(home.locationStale)
        let fresh = sample(31, altitude: 1675)
        home.update(at: fresh.time, with: fresh)
        XCTAssertEqual(home.fix, fresh)
        XCTAssertFalse(home.locationStale)
        XCTAssertFalse(home.elevationStale)
        XCTAssertEqual(home.elevation, 1675)
    }

    func testRejectedSamplesCannotReplaceOrRefreshLastGoodFix() {
        var home = HomeReadings()
        let initial = sample(0)
        home.update(at: start, with: initial)
        home.update(at: start, with: sample(-1))
        home.update(at: start, with: sample(5))
        home.update(at: start.addingTimeInterval(10), with: sample(10, accuracy: -1))
        home.update(at: start.addingTimeInterval(31), with: sample(19))
        XCTAssertEqual(home.fix, initial)
        XCTAssertTrue(home.locationStale)
    }

    func testElevationSurvivesAHorizontalOnlyRefresh() {
        var home = HomeReadings()
        home.update(at: start, with: sample(0))
        for t in [10.0, 20, 30] {
            let next = sample(t, altitude: nil)
            home.update(at: next.time, with: next)
            XCTAssertEqual(home.fix, next)
            XCTAssertEqual(home.elevation, 1664)
            XCTAssertFalse(home.locationStale)
        }
        XCTAssertTrue(home.elevationStale)
    }
}
