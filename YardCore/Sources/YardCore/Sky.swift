import Foundation

/// Works out the light from the race's town and the time, with no signal or location needed.
public enum Sky {
    /// The sun's height above the horizon in degrees. Sunrise and sunset are at about -0.8.
    public static func sunElevation(at date: Date, latitude: Double, longitude: Double) -> Double {
        let rad = Double.pi / 180
        let days = date.timeIntervalSince1970 / 86400 - 10957.5 // since noon UTC, January 1, 2000
        let g = (357.529 + 0.98560028 * days) * rad
        let sunLongitude = (280.459 + 0.98564736 * days + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
        let tilt = (23.439 - 0.00000036 * days) * rad
        let rightAscension = atan2(cos(tilt) * sin(sunLongitude), cos(sunLongitude))
        let declination = asin(sin(tilt) * sin(sunLongitude))
        let siderealDegrees = (280.46062 + 360.98564737 * days).truncatingRemainder(dividingBy: 360)
        let hourAngle = (siderealDegrees + longitude) * rad - rightAscension
        let lat = latitude * rad
        return asin(sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(hourAngle)) / rad
    }

    /// How much of each color set to show. The three always add up to 1.
    public struct Mix: Equatable, Sendable {
        public let night, twilight, day: Double
    }

    /// Night below -10 degrees, full pink and orange around the horizon, day above 10, blended smoothly between.
    public static func mix(sunElevation: Double) -> Mix {
        func smooth(_ x: Double) -> Double { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
        if sunElevation < -1 {
            let up = smooth((sunElevation + 10) / 9)
            return Mix(night: 1 - up, twilight: up, day: 0)
        }
        let up = smooth((sunElevation - 1) / 9)
        return Mix(night: 0, twilight: 1 - up, day: up)
    }
}
