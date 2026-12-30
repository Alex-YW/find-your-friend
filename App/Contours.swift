import SwiftUI

/// Decorative isolines, deliberately confined to the home screen.
struct Contours: View {
    var body: some View {
        Canvas { context, size in
            var curves = Path()
            let w = size.width, h = size.height
            for center in [CGPoint(x: -0.06 * w, y: 0.02 * h),
                           CGPoint(x: 1.1 * w, y: 0.9 * h)] {
                for ring in 1...42 {
                    let radius = CGFloat(ring) * w / 32
                    for step in 0...180 {
                        let t = CGFloat(step) * .pi / 90
                        let r = radius * (1 + 0.09 * sin(4 * t) + 0.04 * cos(9 * t))
                        let y = r * sin(t)
                        let x = r * cos(t) + 0.07 * w * sin(y / w * 13)
                        let p = CGPoint(x: center.x + x, y: center.y + y * 0.87 - x * 0.25)
                        if step == 0 { curves.move(to: p) } else { curves.addLine(to: p) }
                    }
                    curves.closeSubpath()
                }
            }
            context.stroke(curves, with: .color(Color(red: 0.77, green: 0.82, blue: 0.87)), lineWidth: 0.65)
        }
        .overlay(RadialGradient(colors: [.white, .white.opacity(0.08)],
                                center: .center, startRadius: 75, endRadius: 355))
        .background(Color(red: 0.96, green: 0.97, blue: 0.99))
        .accessibilityHidden(true)
    }
}
