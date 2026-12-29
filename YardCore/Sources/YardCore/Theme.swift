import Foundation

public struct RGB: Equatable, Sendable {
    /// 0 to 1, as shown on screen.
    public let r, g, b: Double
    public init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    public init(_ hex: UInt32) {
        self.init(r: Double(hex >> 16 & 255) / 255, g: Double(hex >> 8 & 255) / 255, b: Double(hex & 255) / 255)
    }

    private var linear: [Double] { [r, g, b].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) } }
    var luminance: Double { let c = linear; return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2] }

    public func contrast(with other: RGB) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    // Blending happens in OKLab, so halfway colors look halfway instead of muddy.
    private var lab: [Double] {
        let c = linear
        let l = cbrt(0.4122214708 * c[0] + 0.5363325363 * c[1] + 0.0514459929 * c[2])
        let m = cbrt(0.2119034982 * c[0] + 0.6806995451 * c[1] + 0.1073969566 * c[2])
        let s = cbrt(0.0883024619 * c[0] + 0.2817188376 * c[1] + 0.6299787005 * c[2])
        return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]
    }

    public func mixed(with other: RGB, _ k: Double) -> RGB {
        if k <= 0 { return self }
        if k >= 1 { return other }
        let v = zip(lab, other.lab).map { $0 + ($1 - $0) * k }
        let l = pow(v[0] + 0.3963377774 * v[1] + 0.2158037573 * v[2], 3)
        let m = pow(v[0] - 0.1055613458 * v[1] - 0.0638541728 * v[2], 3)
        let s = pow(v[0] - 0.0894841775 * v[1] - 1.291485548 * v[2], 3)
        func screen(_ x: Double) -> Double { let x = min(1, max(0, x)); return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055 }
        return RGB(r: screen(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                   g: screen(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                   b: screen(-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s))
    }
}

/// The approved "Night trail" colors for one moment: purple at night, pink and orange at sunrise and sunset, golden by day. The main button is purple at night, lilac around sunrise and sunset, and burnt orange only on the cream of daytime, never on purple.
public struct Theme: Equatable, Sendable {
    public let background, skyTop, skyBottom, card, farHill, nearHill, trees, sun: RGB
    public let ink, mutedInk, cardInk, cardMutedInk, skyInk: RGB
    /// `button` sits on the background, `accent` sits on a card.
    public let button, onButton, accent, onAccent: RGB
    /// Anything to tap that isn't the main button. `chosen` is the picked answer. Never white, so it can't be mistaken for a card.
    public let choice, onChoice, chosen, onChosen: RGB
    /// Progress and chart bars on a card.
    public let bar: RGB
    public let line, trail, runner: RGB
    /// 1 at night, 0 in daylight. Fades the stars and headlamp.
    public let darkness: Double
    /// 0 below the horizon, 1 at its highest. Places the sun in the sky.
    public let sunHeight: Double
    public var isDark: Bool { ink == Self.light }
    /// For pickers and fields that sit on a card.
    public var hasDarkCards: Bool { cardInk == Self.light }

    static let light = RGB(0xfffdfb), dark = RGB(0x1a0905)

    private struct Key { let at: Double; let colors: [RGB] }

    // Order: background, sky top, sky bottom, card, far hill, near hill, sun, light button, dark button.
    private static func colors(_ hex: UInt32...) -> [RGB] { hex.map { RGB($0) } }
    private static let night = colors(0x150932, 0x150932, 0x1f0e47, 0x271452, 0x38217a, 0x5d36b3, 0xff9a6a, 0x7c3fe0, 0x8f3410)
    private static let day = colors(0xfffaf3, 0xffc24a, 0xffe79e, 0xffffff, 0xffa07a, 0xf4735e, 0xfff8dc, 0xffc58f, 0xc2460f)
    /// Minutes from sunrise.
    private static let rise: [(Double, [RGB])] = [
        (-95, night),
        (-55, colors(0x3a1455, 0x2c1257, 0x7a2c78, 0x4d2068, 0x6d2f8a, 0x96409c, 0xff9a6a, 0x9a5cf0, 0x8f3410)),
        (-25, colors(0x6b2058, 0x5a1f6b, 0xd9527c, 0x7d2c66, 0xa83a80, 0xc94c78, 0xffa45e, 0xe3a6f2, 0x8f3410)),
        (-11, colors(0xb52f6c, 0xa02e74, 0xf5708a, 0x8f2a62, 0xcf4a83, 0xe8606f, 0xffc07a, 0xf3c4ee, 0x8a2f0c)),
        (-1, colors(0xfa9aa0, 0xee6f9b, 0xff9870, 0xffd2cb, 0xe65c86, 0xf57a5e, 0xffe0a8, 0xf3c4ee, 0x8a2f0c)),
        (12, colors(0xffd3c6, 0xf78fb0, 0xffb26b, 0xfff6f1, 0xf0708f, 0xfb8f52, 0xfff0c4, 0xffc58f, 0xa83a0c)),
        (50, colors(0xffe0bd, 0xffb58c, 0xffd27a, 0xfffaf1, 0xff9a62, 0xffae45, 0xfff6d6, 0xffc58f, 0xbd430e)),
        (110, day)]
    /// Minutes from sunset.
    private static let set: [(Double, [RGB])] = [
        (-120, day),
        (-50, colors(0xffdca8, 0xffb347, 0xffcf80, 0xfffaf0, 0xff9440, 0xf5743f, 0xfff3cf, 0xffc58f, 0xbd430e)),
        (-5, colors(0xffc4ae, 0xfb7a45, 0xff9f86, 0xfff4ee, 0xea4f7d, 0xc93a86, 0xffe2a0, 0xffc58f, 0xb03e0d)),
        (7, colors(0xf98d84, 0xf0605a, 0xff8a78, 0xffd0c2, 0xd63f7c, 0xb83284, 0xffcb86, 0xf3c4ee, 0x8a2f0c)),
        (17, colors(0xb03066, 0xa02c68, 0xf0646c, 0x8c2a60, 0xc03a7c, 0xa0348c, 0xffb070, 0xf3c4ee, 0x8a2f0c)),
        (30, colors(0x6a1d55, 0x571c69, 0xe0566f, 0x7c2a64, 0xa3347c, 0x7d3098, 0xff9a5c, 0xe3a6f2, 0x8f3410)),
        (60, colors(0x34134f, 0x271050, 0x6b2a7a, 0x471e66, 0x612c8c, 0x7436ab, 0xff9a6a, 0x9a5cf0, 0x8f3410)),
        (100, night)]

    public init(_ clock: SunClock) {
        func smooth(_ x: Double) -> Double { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
        // Very short days or nights squeeze the blend so it still fits, instead of jumping.
        let h = clock.halfDay, dayFit = min(1, 2 * h / 230), nightFit = min(1, 2 * (720 - h) / 195)
        // The first number is before the event, so in the dark for sunrise and in daylight for sunset.
        let keys = Self.rise.map { Key(at: -h + $0.0 * ($0.0 < 0 ? nightFit : dayFit), colors: $0.1) }
            + Self.set.map { Key(at: h + $0.0 * ($0.0 < 0 ? dayFit : nightFit), colors: $0.1) }
        let m = clock.minutes
        let c: [RGB]
        if let next = keys.firstIndex(where: { $0.at > m }) {
            if next == 0 { c = keys[0].colors } else {
                let a = keys[next - 1], b = keys[next], k = smooth((m - a.at) / (b.at - a.at))
                c = zip(a.colors, b.colors).map { $0.mixed(with: $1, k) }
            }
        } else { c = keys[keys.count - 1].colors }

        self.init(c, sunHeight: smooth((m + h + 35) / 110) * (1 - smooth((m - h + 80) / 115)),
                  darkness: 1 - smooth((m + h + 60) / 60) * (1 - smooth((m - h) / 50)))
    }

    /// The bright purple of the launch animation, for signing in and Home.
    public static let launch: Theme = {
        // Same order as the other colors. Dark purple is for tapping, pale lavender is for reading and typing.
        let c = colors(0xb757eb, 0xb757eb, 0xcf8cf5, 0xf0e2fc, 0x9b3fd1, 0x7d2ab5, 0xf2f2f7, 0xffffff, 0x7d2ab5)
        return Theme(c, ink: light, button: RGB(0x2e0a4a), onButton: light, accent: RGB(0x4a1470), choice: RGB(0x4a1470), chosen: RGB(0x2e0a4a), sunHeight: 1, darkness: 0.6)
    }()

    private init(_ c: [RGB], ink chosenInk: RGB? = nil, button chosenButton: RGB? = nil, onButton chosenOnButton: RGB? = nil, accent chosenAccent: RGB? = nil,
                 choice chosenChoice: RGB? = nil, chosen chosenChosen: RGB? = nil,
                 sunHeight: Double, darkness: Double) {
        func smooth(_ x: Double) -> Double { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
        func best(_ on: RGB...) -> RGB {
            let l = on.map { Self.light.contrast(with: $0) }.min()!, d = on.map { Self.dark.contrast(with: $0) }.min()!
            return l >= d ? Self.light : Self.dark
        }
        func muted(_ ink: RGB, _ on: RGB) -> RGB {
            var k = 0.3
            while k > 0.01, ink.mixed(with: on, k).contrast(with: on) < 5 { k -= 0.05 }
            return ink.mixed(with: on, max(0, k))
        }
        func pushed(_ color: RGB, _ on: RGB, _ target: Double) -> RGB {
            let to = color.luminance > on.luminance ? Self.light : Self.dark
            var k = 0.0, out = color
            while k < 1, out.contrast(with: on) < target { k += 0.05; out = color.mixed(with: to, k) }
            return out
        }
        background = c[0]; skyTop = c[1]; skyBottom = c[2]; card = c[3]; farHill = c[4]; nearHill = c[5]
        trees = c[5].mixed(with: RGB(0x3d0f3d), 0.28)
        ink = chosenInk ?? best(c[0]); cardInk = best(c[3])
        mutedInk = chosenInk ?? muted(ink, c[0]); cardMutedInk = muted(cardInk, c[3])
        skyInk = chosenInk ?? best(c[1], c[1].mixed(with: c[2], 0.4))
        let lightInk = ink == Self.light, lightCardInk = cardInk == Self.light
        button = chosenButton ?? (lightInk ? pushed(c[7], c[0], 2.8) : pushed(c[8], c[0], 2.8))
        accent = chosenAccent ?? (lightCardInk ? pushed(c[7], c[3], 2) : pushed(c[8], c[3], 2.8))
        bar = pushed(accent, c[3], 3)
        onButton = chosenOnButton ?? best(button); onAccent = best(accent)
        choice = chosenChoice ?? c[3].mixed(with: c[5], lightCardInk ? 0.6 : 0.4); onChoice = best(choice)
        chosen = chosenChosen ?? cardInk.mixed(with: c[4], 0.35); onChosen = best(chosen)
        line = lightCardInk ? c[3].mixed(with: Self.dark, 0.38)
            : c[3].mixed(with: RGB(0xffffff), max(0, 0.45 - c[3].luminance)).mixed(with: Self.dark, 0.13 * smooth((c[3].luminance - 0.3) / 0.5))
        sun = c[0].luminance < 0.05 ? RGB(0xcdb5ff) : c[6].mixed(with: RGB(0xffffff), 0.1)
        trail = lightInk ? RGB(0xe2d3ff) : RGB(0xffffff)
        runner = lightInk ? RGB(0xfbf7ff) : RGB(0x2b0f2e)
        self.sunHeight = sunHeight; self.darkness = darkness
    }

    public var colors: [RGB] {
        [background, skyTop, skyBottom, card, farHill, nearHill, trees]
    }
}
