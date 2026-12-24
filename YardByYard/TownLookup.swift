import MapKit
import YardCore

enum TownLookup {
    /// Asks Apple Maps where the town is. Only the town's name is sent, never the race or the phone's location.
    static func find(_ name: String) async -> Town? {
        await withTaskGroup(of: Town?.self) { group in
            group.addTask {
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = name
                request.resultTypes = .address
                guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
                let place = item.placemark
                let label = [place.locality ?? item.name, place.administrativeArea].compactMap { $0 }.joined(separator: ", ")
                return Town(name: label.isEmpty ? name : label, latitude: place.coordinate.latitude,
                            longitude: place.coordinate.longitude, timeZone: item.timeZone?.identifier)
            }
            group.addTask { try? await Task.sleep(for: .seconds(8)); return nil }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }
}
