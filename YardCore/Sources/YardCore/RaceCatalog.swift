import Foundation

/// A race the app knows about, so its name can be picked instead of typed. Built into the app; new races come with an app update.
public struct CatalogRace: Equatable, Sendable, Identifiable {
    public var id: String { name }
    public let name: String
    /// The town, with its place, so sunrise and sunset work with no signal.
    public let town: Town
    /// The race distance in miles.
    public let miles: Double
}

public enum RaceCatalog {
    /// Checked against each race's official site. Hardrock 100 is left out until its distance is confirmed.
    public static let races: [CatalogRace] = [
        CatalogRace(name: "Western States Endurance Run", town: Town(name: "Olympic Valley, CA", latitude: 39.197, longitude: -120.235, timeZone: "America/Los_Angeles"), miles: 100.2),
        CatalogRace(name: "Leadville Trail 100 Run", town: Town(name: "Leadville, CO", latitude: 39.251, longitude: -106.293, timeZone: "America/Denver"), miles: 100),
        CatalogRace(name: "Badwater 135", town: Town(name: "Death Valley, CA", latitude: 36.23, longitude: -116.77, timeZone: "America/Los_Angeles"), miles: 135),
    ]

    /// Races whose names contain every word typed, ignoring case and accents. Nothing is suggested until something is typed.
    public static func matches(_ typed: String) -> [CatalogRace] {
        func plain(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
        let words = typed.split(separator: " ").map { plain(String($0)) }
        guard !words.isEmpty else { return [] }
        return races.filter { race in words.allSatisfy { plain(race.name).contains($0) } }
    }
}

extension RaceDraft {
    /// Fills in the name, town, kind and distance. The date, start time and how to track stay the athlete's to answer.
    public mutating func pick(_ race: CatalogRace) {
        name = race.name
        town = race.town.name
        foundTown = race.town
        choose(.distance)
        use(.miles)
        raceDistance = race.miles
        loopDistance = nil
    }
}
