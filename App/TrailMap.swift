import SwiftUI

/// Look uphill towards the southeast. The compass rotates by the same angle.
private func mapPoint(_ p: Point) -> CGPoint {
    let c = -0.5, s = sqrt(0.75)
    return CGPoint(x: c * p.east - s * p.north, y: -s * p.east - c * p.north)
}

struct TrailMap: View {
    let resort: Resort
    let fix: Fix?
    let color: Color
    let recenter: Int
    @State private var center: CGPoint?
    @State private var zoom: CGFloat = 1
    @State private var following = false
    @GestureState private var drag = CGSize.zero
    @GestureState private var pinch: MagnifyGesture.Value?

    private var bounds: CGRect {
        resort.routes.flatMap(\.points).reduce(CGRect.null) {
            $0.union(CGRect(origin: mapPoint($1), size: CGSize(width: 1, height: 1)))
        }
    }

    private func focus(_ target: CGPoint?) {
        following = target != nil
        zoom = following ? 3.0 : 1
        center = target
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let area = bounds
            let base = min(size.width * 0.88 / area.width, size.height * 0.58 / area.height)
            let anchor = CGPoint(x: size.width / 2, y: size.height * 0.40)
            let target = fix.map { mapPoint($0.point) }.flatMap { point in
                area.insetBy(dx: -150, dy: -150).contains(point) ? point : nil
            }
            let origin = (following ? target : nil) ?? center ?? CGPoint(x: area.midX, y: area.midY)
            let scale = base * min(16, max(1, zoom * (pinch?.magnification ?? 1)))
            let current = adjusted(origin, drag, pinch, size, anchor, base, area)

            Canvas { context, _ in
                func screen(_ point: Point) -> CGPoint {
                    let local = mapPoint(point)
                    return CGPoint(x: anchor.x + (local.x - current.x) * scale,
                                   y: anchor.y + (local.y - current.y) * scale)
                }
                drawRoutes(in: &context, size: size, magnification: scale / base, screen: screen)
                if let fix {
                    let point = screen(fix.point)
                    func dot(_ radius: CGFloat) -> Path {
                        Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius,
                                               width: 2 * radius, height: 2 * radius))
                    }
                    context.fill(dot(min(95, max(24, fix.accuracy * scale))), with: .color(color.opacity(0.18)))
                    context.fill(dot(13), with: .color(.white))
                    context.fill(dot(10), with: .color(color))
                }
            }
            .background(Color(red: 0.89, green: 0.93, blue: 0.94))
            .contentShape(Rectangle())
            .gesture(MagnifyGesture()
                .updating($pinch) { value, state, _ in state = value }
                .onEnded { value in
                    center = adjusted(origin, .zero, value, size, anchor, base, area)
                    zoom = min(16, max(1, zoom * value.magnification))
                    following = false
                })
            .simultaneousGesture(DragGesture()
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    guard pinch == nil else { return }
                    center = adjusted(origin, value.translation, nil, size, anchor, base, area)
                    following = false
                })
            .onChange(of: recenter) { _, _ in
                focus(following ? nil : target)
            }
            .onChange(of: target, initial: true) { _, point in
                if let point, center == nil || following { focus(point) }
            }
            .overlay(alignment: .top) {
                if fix != nil && target == nil {
                    Text("Outside Wanlong").font(.caption.bold())
                        .padding(9).panel(radius: 12).padding(.top, geometry.safeAreaInsets.top + 76)
                }
            }
            .accessibilityLabel("Wanlong trail map. Pinch to zoom and drag to explore.")
        }
    }

    // Keep the mountain under the initial pinch position as the scale changes.
    private func adjusted(_ origin: CGPoint, _ delta: CGSize, _ gesture: MagnifyGesture.Value?,
                          _ size: CGSize, _ anchor: CGPoint, _ base: CGFloat, _ area: CGRect) -> CGPoint {
        let scale = max(0.0001, base * zoom)
        var x = origin.x - delta.width / scale
        var y = origin.y - delta.height / scale
        if let gesture {
            let factor = 1 / scale - 1 / (base * min(16, max(1, zoom * gesture.magnification)))
            x = origin.x + (gesture.startAnchor.x * size.width - anchor.x) * factor
            y = origin.y + (gesture.startAnchor.y * size.height - anchor.y) * factor
        }
        return CGPoint(x: min(area.maxX + 150, max(area.minX - 150, x)),
                       y: min(area.maxY + 150, max(area.minY - 150, y)))
    }
}

private extension TrailMap {
    func runColor(_ grade: String?) -> Color {
        switch grade {
        case "novice", "easy": return Color(red: 0.12, green: 0.61, blue: 0.39)
        case "intermediate": return Color(red: 0.15, green: 0.49, blue: 0.86)
        case "advanced": return Color(red: 0.87, green: 0.30, blue: 0.31)
        default: return .gray
        }
    }

    func drawRoutes(in context: inout GraphicsContext, size: CGSize,
                    magnification: CGFloat, screen: (Point) -> CGPoint) {
        let lines = resort.routes.map { route -> (Route, [CGPoint], Path) in
            let points = route.points.map(screen)
            var path = Path()
            path.addLines(points)
            return (route, points, path)
        }
        let width = min(5, 2 + magnification * 0.55)
        let ink = Color(white: 0.20)
        for (route, _, path) in lines where route.kind == .run {
            context.stroke(path, with: .color(.white),
                           style: StrokeStyle(lineWidth: min(42, 6 + magnification * 4),
                                              lineCap: .round, lineJoin: .round))
        }
        for (route, _, path) in lines where route.kind == .run {
            context.stroke(path, with: .color(runColor(route.category)),
                           style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        for (route, points, path) in lines where route.kind == .lift {
            context.stroke(path, with: .color(.white), lineWidth: width + 1.5)
            context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: width, dash: [6, 4]))
            for p in [points.first, points.last].compactMap({ $0 }) {
                let station = Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8))
                context.fill(station, with: .color(.white))
                context.stroke(station, with: .color(ink), lineWidth: 2)
            }
        }
        var occupied = [CGRect]()
        if let fix {
            let p = screen(fix.point)
            occupied.append(CGRect(x: p.x - 18, y: p.y - 18, width: 36, height: 36))
        }
        let safe = CGRect(x: 6, y: 102, width: size.width - 12, height: max(0, size.height - 320))
        for (route, points, _) in lines.reversed() where !route.name.isEmpty {
            let lift = route.kind == .lift
            let text = context.resolve(Text(route.name)
                .font(.system(size: lift ? 13 : 12, weight: .semibold))
                .foregroundColor(lift ? .white : ink))
            let measured = text.measure(in: size)
            for fraction in [0.5, 0.3, 0.7] {
                let index = Int(Double(points.count - 1) * fraction)
                let a = points[index], b = points[index + 1]
                let p = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                let box = CGRect(x: p.x - measured.width / 2, y: p.y - measured.height / 2,
                                 width: measured.width, height: measured.height).insetBy(dx: -6, dy: -3)
                guard safe.contains(box), !occupied.contains(where: { $0.intersects(box) }) else { continue }
                occupied.append(box.insetBy(dx: -8, dy: -9))
                context.fill(Path(roundedRect: box, cornerRadius: 6),
                             with: .color(lift ? ink : .white.opacity(0.93)))
                context.draw(text, at: p, anchor: .center)
                break
            }
        }
    }
}
