import SwiftUI
import YardCore

private extension GraphicsContext {
    /// The runner, in thick rounded strokes, facing right.
    func drawRunner(at origin: CGPoint, scale: CGFloat, color: Color) {
        var c = self
        c.translateBy(x: origin.x, y: origin.y)
        c.scaleBy(x: scale, y: scale)
        c.fill(Path(ellipseIn: CGRect(x: 51.5, y: 1.5, width: 19, height: 19)), with: .color(color))
        let limbs: [(CGFloat, [(CGFloat, CGFloat)])] = [
            (4, [(62, 5), (74, 7)]), (17, [(53, 31), (45, 60)]), (7.5, [(52, 29), (33, 41), (39, 57)]),
            (7.5, [(55, 30), (63, 47), (78, 39)]), (10, [(46, 62), (68, 72), (64, 96)]), (7, [(64, 97), (74, 98)]),
            (10, [(44, 62), (36, 85), (13, 82)]), (7, [(12, 82), (7, 91)])]
        for (width, points) in limbs {
            var p = Path()
            p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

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

/// The trail at the top of setup pages. The runner moves along it as questions are answered.
struct TrailScene: View, Animatable {
    @Environment(\.theme) private var theme
    /// 0 to 1, or nil for the scenery alone.
    var progress: Double?

    var animatableData: Double {
        get { progress ?? 0 }
        set { if progress != nil { progress = newValue } }
    }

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
            c.drawSun(x: 196, y: b - 72, radius: 58, color: Color(theme.sun).opacity(0.35))
            c.drawSun(x: 196, y: b - 72, radius: 40, color: Color(theme.sun))
            c.fill(hill(far), with: .color(Color(theme.farHill).opacity(0.6)))
            c.fill(hill(middle), with: .color(Color(theme.farHill)))
            for (x, k) in [(24, 0.8), (40, 1.1), (352, 1), (370, 0.75)] as [(CGFloat, CGFloat)] {
                c.drawTree(x: x, base: middle(x) + 3, width: 18 * k, height: 30 * k, color: Color(theme.trees))
            }
            c.fill(hill(near), with: .color(Color(theme.nearHill)))
            if let progress {
                let x = 34 + progress * 290
                c.stroke(line(near, 16, 356), with: .color(Color(theme.trail)), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [1, 9]))
                c.stroke(line(near, 16, x), with: .color(Color(theme.trail)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                let flag = CGPoint(x: 356, y: near(356) - 1)
                var pole = Path(); pole.move(to: flag); pole.addLine(to: CGPoint(x: flag.x, y: flag.y - 34))
                c.stroke(pole, with: .color(Color(theme.runner)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                var cloth = Path()
                cloth.addLines([CGPoint(x: flag.x, y: flag.y - 34), CGPoint(x: flag.x + 20, y: flag.y - 27), CGPoint(x: flag.x, y: flag.y - 19)])
                c.fill(cloth, with: .color(Color(theme.button)))
                c.drawRunner(at: CGPoint(x: x - 22, y: near(x) - 51), scale: 0.52, color: Color(theme.runner))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The large scene on the Welcome screen.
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
            c.drawRunner(at: pt(120, 76), scale: 1.62, color: Color(RGB(0x2b0f2e)))
        }
        .aspectRatio(390 / 330, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(theme.isDark ? "A runner on a trail in front of the moon" : "A runner on a trail in front of the sun")
        .accessibilityAddTraits(.isImage)
    }
}
