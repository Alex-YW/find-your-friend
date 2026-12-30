import XCTest
@testable import SkiCore

final class ActivityTests: XCTestCase {
    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)
    private var resort: Resort!
    private var tracker = ActivityTracker()

    override func setUpWithError() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Resources/Wanlong.geojson")
        resort = try Resort(data: Data(contentsOf: file))
    }

    func testMapSnapshot() {
        XCTAssertEqual(resort.routes.filter { $0.kind == .lift }.count, 9)
        XCTAssertEqual(resort.routes.filter { $0.kind == .run }.count, 35)
        for route in resort.routes {
            for (a,b) in zip(route.points, route.points.dropFirst()) {
                XCTAssertTrue((1...2_100).contains(a.distance(to: b)))
            }
        }
    }

    // Synthetic 1 Hz fixes near the lower part of 五索, with alternating lateral noise.
    func sample(_ second: Int, travel: Double, ascent: Double?, accuracy: Double = 5,
                speed: Double = 5, lat: Double = 40.9655391, lon: Double = 115.3839154) {
        let time = epoch.addingTimeInterval(Double(second))
        let fix = Fix(time: time, latitude: lat - travel * 0.0000066,
                      longitude: lon + travel * 0.0000081 + (second.isMultiple(of: 2) ? 0.00002 : -0.00002),
                      accuracy: accuracy, altitude: ascent.map { 1664 + $0 },
                      verticalAccuracy: 4, speed: speed)
        tracker.receive(fix, at: time, resort: resort)
    }

    func testUphillRideAndStop() {
        for t in 0...14 { sample(t, travel: 5 * Double(t), ascent: Double(t)) }
        XCTAssertEqual(tracker.activity, .lift("五索"))
        for t in 15...32 { sample(t, travel: 70, ascent: 14, speed: 0) }
        XCTAssertEqual(tracker.activity, .stationary)
    }

    func testDescentBeneathLift() {
        for t in 0...14 { sample(t, travel: -9 * Double(t), ascent: -2 * Double(t), speed: 9) }
        XCTAssertEqual(tracker.activity, .skiing(.offPiste))
    }

    // Parallel descents at 10 m/s, starting on 金龙道 or offset toward 恐龙道.
    private func descend(_ t: Int, west: Double) {
        sample(t, travel: 0, ascent: -3 * Double(t), speed: 10,
               lat: 40.95752 + Double(t) * 0.00009,
               lon: 115.39815 + Double(t) * 0.000012 - west / 84_170)
    }

    func testNamedDownhillRun() {
        for t in 0...12 { descend(t, west: 0) }
        XCTAssertEqual(tracker.activity, .skiing(.onPiste("金龙道")))
    }

    func testSkiingBetweenRunsAwayFromLifts() {
        for t in 0...12 { descend(t, west: 55) }
        XCTAssertEqual(tracker.activity, .skiing(.offPiste))
    }

    func testPisteEdgeDoesNotEraseSkiing() {
        for t in 0...12 { descend(t, west: 26) }
        XCTAssertEqual(tracker.activity, .skiing(.uncertain))
    }

    func testLeavingAndRejoiningRun() {
        for t in 0...10 { descend(t, west: 0) }
        XCTAssertEqual(tracker.activity, .skiing(.onPiste("金龙道")))
        for t in 11...16 { descend(t, west: 9 * Double(t - 10)) }
        XCTAssertEqual(tracker.activity, .skiing(.offPiste))
        for t in 17...22 { descend(t, west: 9 * Double(22 - t)) }
        XCTAssertEqual(tracker.activity, .skiing(.onPiste(nil)))
    }

    func testUnnamedMappedRunIsStillOnPiste() {
        for t in 0...10 {
            sample(t, travel: 0, ascent: -Double(t), speed: 9,
                   lat: 40.95453, lon: 115.38995 - Double(t) * 0.000105)
        }
        XCTAssertEqual(tracker.activity, .skiing(.onPiste(nil)))
    }

    func testDownhillOutsideWanlongDoesNotCountAsOffPiste() {
        for t in 0...12 { sample(t, travel: -8 * Double(t), ascent: -Double(t), lat: 40.5) }
        XCTAssertEqual(tracker.activity, .unknown)
    }

    func testLevelTravelBetweenRunsIsNotSkiing() {
        for t in 0...12 {
            sample(t, travel: 0, ascent: 0, speed: 8,
                   lat: 40.95752 + Double(t) * 0.00007, lon: 115.39755)
        }
        XCTAssertEqual(tracker.activity, .unknown)
    }

    func testOffResortAndMissingAltitude() {
        for t in 0...14 { sample(t, travel: Double(t) * 4, ascent: Double(t), lat: 40.5) }
        XCTAssertEqual(tracker.activity, .unknown)
        for t in 26...40 { sample(t, travel: Double(t) * 4, ascent: nil) }
        XCTAssertEqual(tracker.activity, .unknown)
    }

    func testBadFixJumpAndExpiry() {
        for t in 0...12 { sample(t, travel: 0, ascent: 0, speed: 0) }
        XCTAssertEqual(tracker.activity, .stationary)
        sample(13, travel: 100, ascent: 1)
        XCTAssertEqual(tracker.latest?.time, epoch.addingTimeInterval(12))
        sample(14, travel: 0, ascent: 0, accuracy: 70)
        XCTAssertEqual(tracker.activity, .unknown)
        tracker.expire(at: epoch.addingTimeInterval(25))
        XCTAssertNil(tracker.latest)
    }

    func testBetweenParallelLiftsDoesNotGuessName() {
        // Midway between 一索 and 二索, with uncertainty larger than their separation.
        for t in 0...14 {
            sample(t, travel: 0, ascent: Double(t), accuracy: 10,
                   lat: 40.96545 - Double(t) * 0.000041,
                   lon: 115.39158 + Double(t) * 0.000022)
        }
        XCTAssertEqual(tracker.activity, .lift(nil))
    }

    func testOldFixCannotResurrectExpiredRide() throws {
        for t in 0...12 { sample(t, travel: Double(t) * 4, ascent: Double(t)) }
        let old = try XCTUnwrap(tracker.latest)
        tracker.receive(old, at: epoch.addingTimeInterval(24), resort: resort)
        XCTAssertNil(tracker.latest)
        XCTAssertEqual(tracker.activity, .unknown)
        sample(25, travel: 90, ascent: 22)
        XCTAssertEqual(tracker.activity, .unknown)
    }
}
