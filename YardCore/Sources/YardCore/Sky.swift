import Foundation

/// Where the sun is, worked out from the race's town and the time, with no signal or location tracking.
public struct SunClock: Equatable, Sendable {
    /// Minutes from the middle of the solar day, -720 to 720.
    public let minutes: Double
    /// Minutes from sunrise to the middle of the day, and from there to sunset. 0 when the sun never rises, 720 when it never sets.
    public let halfDay: Double

    public init(minutes: Double, halfDay: Double) { self.minutes = minutes; self.halfDay = halfDay }

    public init(at date: Date, latitude: Double, longitude: Double) {
        let rad = Double.pi / 180
        let days = date.timeIntervalSince1970 / 86400 - 10957.5 // since noon UTC, January 1, 2000
        let g = (357.529 + 0.98560028 * days) * rad
        let sunLongitude = (280.459 + 0.98564736 * days + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
        let tilt = 23.439 * rad
        let rightAscension = atan2(cos(tilt) * sin(sunLongitude), cos(sunLongitude)) / rad
        let declination = asin(sin(tilt) * sin(sunLongitude))
        let hourAngle = (280.46062 + 360.98564737 * days + longitude - rightAscension).remainder(dividingBy: 360)
        let lat = min(89.9, max(-89.9, latitude)) * rad
        let cosHalf = (sin(-0.833 * rad) - sin(lat) * sin(declination)) / (cos(lat) * cos(declination))
        minutes = hourAngle * 4
        halfDay = acos(min(1, max(-1, cosHalf))) / rad * 4
    }

    /// The sun from the phone's clock alone, for when there's no town. Uses the time zone and the time of year, never the location,
    /// so sunrise and sunset can be off by up to an hour or so.
    public init(at date: Date, timeZone: TimeZone) {
        let hours = Double(timeZone.secondsFromGMT(for: date)) - timeZone.daylightSavingTimeOffset(for: date)
        let south = ["Australia/", "Antarctica/", "Pacific/Auckland", "Africa/Johannesburg", "America/Sao_Paulo", "America/Argentina/", "America/Santiago", "America/Montevideo"]
        self.init(at: date, latitude: south.contains { timeZone.identifier.hasPrefix($0) } ? -34 : 39, longitude: hours / 240)
    }

    /// Fixed looks, for "Always day" and "Always night".
    public static let midday = SunClock(minutes: 0, halfDay: 322)
    public static let sunrise = SunClock(minutes: -312, halfDay: 322)
    public static let midnight = SunClock(minutes: 720, halfDay: 322)
}
