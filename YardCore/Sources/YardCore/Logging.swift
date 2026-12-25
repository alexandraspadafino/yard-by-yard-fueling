import Foundation

public enum Feeling: String, Codable, CaseIterable, Sendable {
    case nausea = "Nausea", lowEnergy = "Low energy", cramping = "Cramping", hot = "Hot", cold = "Cold", good = "Feeling good"
    /// These two steer the next suggestions toward salty or sweet foods.
    case salty = "Craving salty", sweet = "Craving sweet"

    /// The feelings that change what's suggested.
    public static let steering: Set<Feeling> = [.nausea, .salty, .sweet]
}

/// What someone noticed or was told. The app records it and never interprets it.
public struct Note: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let loop: Int
    public let at: Date
    public let by: String
    public let text: String
    public let feelings: [Feeling]
    public var isDeleted: Bool
    public var stamp: Stamp
}

extension RaceBook {
    /// Logs several foods as one action, so one Undo takes them all back.
    public mutating func logTogether(_ amounts: [UUID: Double], loop: Int, by person: String, device: String, at date: Date) {
        for (food, amount) in amounts where foods[food] != nil { log.log(food, amount: amount, loop: loop, by: person, device: device, at: date) }
    }

    /// The entries from the most recent action in this loop.
    public func lastBatch(inLoop loop: Int) -> [Entry] {
        let entries = log.entries(inLoop: loop)
        return entries.last.map { last in entries.filter { $0.loggedAt == last.loggedAt && $0.loggedBy == last.loggedBy } } ?? []
    }

    public mutating func undoLast(inLoop loop: Int, device: String) {
        for entry in lastBatch(inLoop: loop) { log.delete(entry.id, device: device) }
    }

    public func amounts(_ entries: [Entry]) -> [UUID: Double] { entries.reduce(into: [:]) { $0[$1.foodID, default: 0] += $1.amount } }

    /// True once food has been logged on top of the scheduled items. After that, the screen stops suggesting.
    public func hasLoggedFood(inLoop loop: Int) -> Bool {
        let planned = due(inLoop: loop).reduce(into: [UUID: Double]()) { $0[$1.foodID, default: 0] += $1.servings ?? 0 }
        return amounts(log.entries(inLoop: loop)).contains { $0.value > (planned[$0.key] ?? 0) + 0.001 }
    }

    /// Foods logged in this loop that may hold carbs or sodium the totals don't have.
    /// Pills, powders and water often list only what they're for, so they count only when nothing is filled in.
    public func incompleteFoods(inLoop loop: Int) -> [String] {
        Set(log.entries(inLoop: loop).map(\.foodID)).compactMap { foods[$0] }
            .filter { $0.canSuggest ? $0.label[.carbs] == nil : $0.label == NutritionLabel() }.map(\.name).sorted()
    }

    public func nextCaffeine(after date: Date) -> CaffeineTime? { plan.caffeine.filter { $0.at > date }.min { $0.at < $1.at } }

    /// "2 × Gel + Banana", in a steady order. The number never wraps away from its food.
    public func names(_ amounts: [UUID: Double]) -> String {
        amounts.compactMap { id, n in foods[id].map { ($0.name, n) } }.sorted { $0.0 < $1.0 }
            .map { $0.1 == 1 ? $0.0 : "\($0.1.formatted(.number.precision(.fractionLength(0...2))))\u{a0}×\u{a0}\($0.0)" }.joined(separator: " + ")
    }

    /// The food with this name, or a new one whose nutrition can be filled in later.
    public func food(named name: String) -> Food {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return foods.values.first { $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame } ?? Food(name: name)
    }
}
