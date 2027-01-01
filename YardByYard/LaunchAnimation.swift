import SwiftUI
import YardCore

/// Where the first screen shows the logo and name, so the launch animation can glide them there.
struct BrandKey: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}

/// The logo and name at the top of the sign-in and Home screens. Invisible until the launch animation has landed on it.
struct BrandHeader: View {
    @Environment(\.isLaunching) private var isLaunching
    @Environment(\.theme) private var theme
    static let nameSize: CGFloat = 46

    var body: some View {
        VStack(spacing: 2) {
            LaunchLogo(lap: 1, tint: Color(theme.ink)).frame(width: 96, height: 96)
                .anchorPreference(key: BrandKey.self, value: .bounds) { ["logo": $0] }
            Text("Yard by Yard").font(.custom("BarlowCondensed-Bold", fixedSize: Self.nameSize)).foregroundStyle(Color(theme.ink)).fixedSize()
                .anchorPreference(key: BrandKey.self, value: .bounds) { ["name": $0] }
        }
        .opacity(isLaunching ? 0 : 1)
        .accessibilityElement(children: .ignore).accessibilityLabel("Yard by Yard").accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Fades in once the launch animation has landed.
    func appearsAfterLaunch() -> some View { modifier(AppearsAfterLaunch()) }
}
private struct AppearsAfterLaunch: ViewModifier {
    @Environment(\.isLaunching) private var isLaunching
    func body(content: Content) -> some View {
        // Made new when the animation lands. Buttons that were there but invisible could ignore their first tap,
        // when VoiceOver had read the screen meanwhile.
        ZStack {
            if isLaunching { content.hidden() } else { content.transition(.opacity) }
        }
        .animation(.easeOut(duration: 0.45), value: isLaunching)
    }
}

/// Shown once over the first screen on a cold launch. The measurements come from design/LAUNCH_ANIMATION.md.
/// It ends by gliding the logo and name to their places on the screen below. Both use the sky's colors for the time of day.
struct LaunchAnimation: View {
    /// The sky colors for the time the app opened.
    let theme: Theme
    let logo: CGRect?
    let name: CGRect?
    /// Set by a tap anywhere.
    let isSkipped: Bool
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How much of the lap is done, from 0 to 1.
    @State private var lap = 0.0
    @State private var hasLanded = false
    @State private var isLeaving = false

    var body: some View {
        GeometryReader { screen in
            let scale = screen.size.height / 874
            let center = CGPoint(x: screen.size.width / 2, y: 348.5 * scale)
            let nameFont = UIFont(name: "BarlowCondensed-Bold", size: 64), tall = nameFont?.lineHeight ?? 77
            // The spec places the name by its baseline.
            let nameCenter = CGPoint(x: center.x, y: 540.5 * scale - (nameFont?.ascender ?? 64) + tall / 2)
            let toLogo = hasLanded ? logo : nil, toName = hasLanded ? name : nil
            Color(theme.background)
                .overlay {
                    ForEach(0..<8) { i in
                        let radius = 299 + 38 * Double(i)
                        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                            .stroke(Color(theme.ink).opacity(0.34 - 0.035 * Double(i)), lineWidth: 2)
                    }
                    .opacity(hasLanded ? 0 : 1)
                }
                .overlay {
                    LaunchLogo(lap: reduceMotion ? 1 : lap, tint: Color(theme.ink)).frame(width: 184, height: 184)
                        .scaleEffect((toLogo?.width ?? 184) / 184)
                        .position(toLogo.map { CGPoint(x: $0.midX, y: $0.midY) } ?? center)
                }
                .overlay {
                    Text("Yard by Yard").font(.custom("BarlowCondensed-Bold", fixedSize: 64)).foregroundStyle(Color(theme.ink)).fixedSize()
                        .scaleEffect(toName == nil ? 1 : BrandHeader.nameSize / 64)
                        .position(toName.map { CGPoint(x: $0.midX, y: $0.midY) } ?? nameCenter)
                }
                .overlay(alignment: .top) {
                    Text("Fuel smarter every ultra").font(.custom("Barlow-Medium", fixedSize: 18)).foregroundStyle(Color(theme.ink)).fixedSize()
                        .alignmentGuide(.top) { $0[.firstTextBaseline] - 581.5 * scale }
                        .opacity(hasLanded ? 0 : 1)
                }
        }
        .allowsHitTesting(false)
        .onChange(of: isSkipped) { land() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Yard by Yard")
        .task {
            do {
                if reduceMotion {
                    try await Task.sleep(for: .seconds(0.6))
                } else {
                    try await Task.sleep(for: .seconds(0.3))
                    withAnimation(.timingCurve(0.45, 0.05, 0.25, 1, duration: 2)) { lap = 1 }
                    try await Task.sleep(for: .seconds(2 + 0.4))
                }
                land()
            } catch {} // The page went away.
        }
    }

    private func land() {
        guard !isLeaving else { return }
        isLeaving = true
        if reduceMotion { return finish() }
        withAnimation(.easeInOut(duration: 0.55)) { lap = 1; hasLanded = true } completion: { finish() }
    }
}

struct LaunchLogo: View {
    let lap: Double
    /// The ink of the sky the logo sits on.
    var tint: Color = .white

    var body: some View {
        ZStack {
            LogoRing()
                .fill(tint.opacity(0.83))
                .mask { LapSoFar(lap: lap) }
            LogoDot().fill(tint).rotationEffect(.degrees(360 * lap))
            LogoPath(data: Self.drop, x: 59.86, y: 56.954).fill(tint)
            LogoPath(data: Self.apple, x: 94.44, y: 82.434).fill(tint)
        }
    }

    private static let drop = "M 26.087 0 C 26.136 0.058 40.78 17.43 48.103 35.069 C 43.387 35.884 39.152 38.134 35.906 41.705 C 31.774 46.251 29.575 52.559 29.575 59.844 C 29.575 65.481 31.009 71.646 33.314 77.236 C 30.985 77.908 28.554 78.26 26.087 78.26 C 19.168 78.26 12.533 75.511 7.641 70.619 C 2.749 65.727 0 59.092 0 52.173 C 0 30.917 26.087 0 26.087 0 Z"
    private static let apple = "M 30.174 17.601 C 31.012 7.543 38.555 0 50.289 0 C 51.407 0 51.826 0.698 51.547 2.095 C 50.289 9.22 46.099 14.249 39.393 17.601 C 51.966 12.572 63.7 20.954 63.7 34.364 C 63.7 46.937 55.318 63.7 46.099 66.214 C 40.232 67.891 36.041 63.7 31.85 63.7 C 27.659 63.7 23.468 67.891 17.601 66.214 C 8.382 63.7 0 46.937 0 34.364 C 0 21.792 7.543 14.249 17.601 14.249 C 22.63 14.249 26.821 16.763 30.174 17.601 Z"
}

// The shapes below are drawn in a 200 x 200 box, then scaled to fit.

private extension Path {
    func fitted(to rect: CGRect) -> Path {
        applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 200, y: rect.height / 200))
    }
}

/// Thin at the start of the lap and thick at the end, with rounded ends.
private struct LogoRing: Shape {
    func path(in rect: CGRect) -> Path {
        func thickness(_ a: Double) -> Double { 4 + 23 * pow((a - 24) / 310, 1.15) }
        /// Degrees clockwise from 12 o'clock.
        func point(_ a: Double, _ radius: Double) -> CGPoint {
            let turn = a * .pi / 180
            return CGPoint(x: 100 + radius * sin(turn), y: 100 - radius * cos(turn))
        }
        let angles = Array(stride(from: 24.0, through: 334, by: 1))
        var path = Path()
        path.addLines(angles.map { point($0, 94) } + angles.reversed().map { point($0, 94 - thickness($0)) })
        path.closeSubpath()
        // Half circles, running the same way around as the ring so the two fill as one shape.
        for (a, start) in [(334.0, -90.0), (24.0, 90.0)] {
            let half = thickness(a) / 2
            path.addArc(center: point(a, 94 - half), radius: half, startAngle: .degrees(a + start), endAngle: .degrees(a + start + 180), clockwise: false)
            path.closeSubpath()
        }
        return path.fitted(to: rect)
    }
}

/// The part of the ring the dot has already passed.
private struct LapSoFar: Shape {
    var lap: Double
    var animatableData: Double {
        get { lap }
        set { lap = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard lap > 0 else { return Path() }
        var arc = Path()
        // SwiftUI measures from 3 o'clock, so -12 degrees from the top is -102.
        arc.addRelativeArc(center: CGPoint(x: 100, y: 100), radius: 80, startAngle: .degrees(-102), delta: .degrees(360 * min(lap, 1)))
        return arc.strokedPath(StrokeStyle(lineWidth: 38, lineCap: .butt)).fitted(to: rect)
    }
}

private struct LogoDot: Shape {
    func path(in rect: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: 102.93 - 10, y: 16.05 - 10, width: 20, height: 20)).fitted(to: rect)
    }
}

/// An SVG path made only of M, C and Z commands.
private struct LogoPath: Shape {
    let data: String
    let x: Double, y: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var numbers: [Double] = []
        for part in data.split(separator: " ") {
            if let number = Double(part) { numbers.append(number) } else { numbers = [] }
            if part == "Z" { path.closeSubpath() }
            let points = stride(from: 0, to: numbers.count - 1, by: 2).map { CGPoint(x: numbers[$0] + x, y: numbers[$0 + 1] + y) }
            if path.isEmpty, points.count == 1 { path.move(to: points[0]) }
            if points.count == 3 { path.addCurve(to: points[2], control1: points[0], control2: points[1]) }
        }
        return path.fitted(to: rect)
    }
}
