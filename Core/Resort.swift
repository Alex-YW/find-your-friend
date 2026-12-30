import Foundation

/// Local east/north metres. At Wanlong's scale a single tangent plane is sufficient.
struct Point: Equatable {
    let east: Double
    let north: Double

    init(east: Double, north: Double) {
        self.east = east
        self.north = north
    }

    init(latitude: Double, longitude: Double) {
        self.init(east: (longitude - 115.39) * 84_170, north: (latitude - 40.96) * 111_050)
    }

    func distance(to other: Point) -> Double {
        hypot(east - other.east, north - other.north)
    }

    /// Map metres with the app's uphill bearing (120°) at the top.
    var mapPoint: CGPoint {
        let c = -0.5, s = sqrt(0.75)
        return CGPoint(x: c * east - s * north, y: -s * east - c * north)
    }
}

struct Route {
    enum Kind: String, Decodable { case lift, run }
    let kind: Kind
    let name: String
    let category: String?
    let points: [Point]

    /// Nearest point on the polyline, including the distance along it in travel order.
    func project(_ point: Point) -> (offset: Double, progress: Double) {
        var best = (offset: Double.infinity, progress: 0.0)
        var length = 0.0
        for (a, b) in zip(points, points.dropFirst()) {
            let dx = b.east - a.east, dy = b.north - a.north
            let distance = hypot(dx, dy)
            guard distance > 0 else { continue }
            let dot = (point.east - a.east) * dx + (point.north - a.north) * dy
            let t = min(1, max(0, dot / (distance * distance)))
            let closest = Point(east: a.east + dx * t, north: a.north + dy * t)
            let offset = closest.distance(to: point)
            if offset < best.offset { best = (offset, length + distance * t) }
            length += distance
        }
        return best
    }
}

struct Resort {
    let routes: [Route]
    let mapBounds: CGRect

    // The same outer limit as the map's location marker. This is not a resort boundary.
    func covers(_ point: Point) -> Bool {
        mapBounds.insetBy(dx: -150, dy: -150).contains(point.mapPoint)
    }

    private struct Collection: Decodable {
        struct Feature: Decodable {
            struct Properties: Decodable {
                let name: String
                let category: String?
                let kind: Route.Kind
            }
            struct Geometry: Decodable {
                let type: String
                let coordinates: [[Double]]
            }
            let properties: Properties
            let geometry: Geometry
        }
        let features: [Feature]
    }

    enum MapError: Error { case invalidMap }

    init(data: Data) throws {
        let collection = try JSONDecoder().decode(Collection.self, from: data)
        guard !collection.features.isEmpty else { throw MapError.invalidMap }
        routes = try collection.features.map { feature in
            let meta = feature.properties
            let line = feature.geometry.coordinates
            guard feature.geometry.type == "LineString", line.count >= 2,
                  line.allSatisfy({ $0.count == 3 && (115.34...115.43).contains($0[0])
                      && (40.92...40.99).contains($0[1]) && (1400...2200).contains($0[2]) }),
                  let start = line.first, let end = line.last,
                  meta.kind == .lift ? start[2] < end[2] : start[2] > end[2]
            else { throw MapError.invalidMap }
            let points = line.map { Point(latitude: $0[1], longitude: $0[0]) }
            return Route(kind: meta.kind, name: meta.name, category: meta.category, points: points)
        }
        mapBounds = routes.flatMap(\.points).reduce(CGRect.null) {
            $0.union(CGRect(origin: $1.mapPoint, size: CGSize(width: 1, height: 1)))
        }
    }
}
