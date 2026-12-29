import SwiftUI
import YardCore

private extension GraphicsContext {
    func drawTree(x: CGFloat, base: CGFloat, width: CGFloat, height: CGFloat, color: Color) {
        var p = Path()
        p.addLines([CGPoint(x: x - width / 2, y: base), CGPoint(x: x, y: base - height), CGPoint(x: x + width / 2, y: base)])
        p.closeSubpath()
        fill(p, with: .color(color))
    }

    /// Stars that fade in as it gets dark.
    func drawStars(_ points: [(CGFloat, CGFloat)], theme: Theme) {
        for (x, y) in points { drawSun(x: x, y: y, radius: 2, color: Color(RGB(0xfffdfb)).opacity(theme.darkness)) }
    }

    func drawSun(x: CGFloat, y: CGFloat, radius: CGFloat, color: Color) {
        fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
    }
}

/// The strip of trail at the top of setup pages.
struct TrailScene: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 390, h = size.height / scale, b = h - 34
            var c = context
            c.scaleBy(x: scale, y: scale)
            func wave(_ y: CGFloat, _ a: CGFloat, _ w: CGFloat, _ p: CGFloat) -> (CGFloat) -> CGFloat { { y + a * sin($0 / w + p) } }
            let near = wave(b, 7, 46, 1), middle = wave(b - 30, 13, 60, 3.4), far = wave(b - 56, 15, 48, 0.6)
            func line(_ f: (CGFloat) -> CGFloat, _ from: CGFloat, _ to: CGFloat) -> Path {
                var p = Path()
                p.addLines((stride(from: from, to: to, by: 5) + [to]).map { CGPoint(x: $0, y: f($0)) })
                return p
            }
            func hill(_ f: (CGFloat) -> CGFloat) -> Path {
                var p = line(f, 0, 390)
                p.addLine(to: CGPoint(x: 390, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
                return p
            }
            c.fill(Path(CGRect(x: 0, y: 0, width: 390, height: h)),
                   with: .linearGradient(Gradient(colors: [Color(theme.skyTop), Color(theme.skyBottom)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            c.drawStars([(28, 62), (74, 96), (112, 58), (268, 72), (306, 100), (348, 60), (376, 92)], theme: theme)
            // The sun rises from behind the hills and sets there again, and the moon takes over at night.
            c.drawSun(x: 268, y: b - 66, radius: 22, color: Color(RGB(0xcdb5ff)).opacity(theme.darkness))
            let sun = b - 72 + 90 * (1 - theme.sunHeight)
            c.drawSun(x: 196, y: sun, radius: 58, color: Color(theme.sun).opacity(0.35 * theme.sunHeight))
            c.drawSun(x: 196, y: sun, radius: 40, color: Color(theme.sun))
            c.fill(hill(far), with: .color(Color(theme.farHill).opacity(0.6)))
            c.fill(hill(middle), with: .color(Color(theme.farHill)))
            for (x, k) in [(24, 0.8), (40, 1.1), (352, 1), (370, 0.75)] as [(CGFloat, CGFloat)] {
                c.drawTree(x: x, base: middle(x) + 3, width: 18 * k, height: 30 * k, color: Color(theme.trees))
            }
            c.fill(hill(near), with: .color(Color(theme.nearHill)))
        }
        .accessibilityHidden(true)
    }
}

/// The large scene on the sign-in and Home screens, with a runner on the trail.
struct WelcomeScene: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Canvas { context, size in
            var c = context
            c.scaleBy(x: size.width / 390, y: size.width / 390)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            c.drawStars([(22, 40), (48, 104), (70, 18), (30, 150), (318, 30), (352, 84), (372, 28), (336, 128)], theme: theme)
            c.drawSun(x: 195, y: 138, radius: 112, color: Color(theme.sun))
            var far = Path()
            far.move(to: pt(0, 214))
            far.addCurve(to: pt(130, 190), control1: pt(50, 160), control2: pt(90, 158))
            far.addCurve(to: pt(262, 168), control1: pt(170, 222), control2: pt(215, 150))
            far.addCurve(to: pt(390, 152), control1: pt(309, 186), control2: pt(340, 200))
            far.addLine(to: pt(390, 330)); far.addLine(to: pt(0, 330)); far.closeSubpath()
            c.fill(far, with: .color(Color(theme.farHill)))
            var near = Path()
            near.move(to: pt(0, 250))
            near.addCurve(to: pt(210, 232), control1: pt(70, 222), control2: pt(140, 238))
            near.addCurve(to: pt(390, 234), control1: pt(280, 226), control2: pt(330, 216))
            near.addLine(to: pt(390, 330)); near.addLine(to: pt(0, 330)); near.closeSubpath()
            c.fill(near, with: .color(Color(theme.nearHill)))
            for (x, base, w, h) in [(53, 246, 34, 62), (78, 246, 24, 42), (336, 238, 36, 70), (362, 240, 24, 44)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                c.drawTree(x: x, base: base, width: w, height: h, color: Color(theme.nearHill))
            }
            var path = Path()
            path.move(to: pt(150, 330))
            path.addCurve(to: pt(246, 262), control1: pt(176, 296), control2: pt(262, 288))
            path.addCurve(to: pt(118, 238), control1: pt(230, 236), control2: pt(150, 246))
            path.addLine(to: pt(128, 236))
            path.addCurve(to: pt(292, 264), control1: pt(176, 242), control2: pt(290, 240))
            path.addCurve(to: pt(262, 330), control1: pt(294, 288), control2: pt(262, 300))
            path.closeSubpath()
            c.fill(path, with: .color(Color(theme.background).opacity(0.85)))
        }
        .overlay {
            GeometryReader { scene in
                let s = scene.size.width / 390
                Image("Runner").resizable().frame(width: 129 * s, height: 180 * s).position(x: 200 * s, y: 176 * s)
            }
        }
        .aspectRatio(390 / 330, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("A person running on a trail through the hills")
        .accessibilityAddTraits(.isImage)
    }
}
