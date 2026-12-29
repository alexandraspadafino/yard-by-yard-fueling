import Foundation

public enum Feeling: String, Codable, CaseIterable, Sendable {
    case nausea = "Nausea", lowEnergy = "Low energy", cramping = "Cramping", hot = "Hot", cold = "Cold", good = "Feeling good"
    /// These two steer the next suggestions toward salty or sweet foods.
    case salty = "Craving salty", sweet = "Craving sweet"

    /// Shown as "Good" on its button. The stored word stays the same, so older races still open.
    public var title: String { self == .good ? "Good" : rawValue }
    /// The order of the buttons.
    public static let shown: [Feeling] = [.good, .lowEnergy, .nausea, .cramping, .hot, .cold, .salty, .sweet]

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
        return amounts(log.entries(inLoop: loop)).contains { $0.key != Food.water.id && foods[$0.key]?.isElectrolyte != true && foods[$0.key]?.isBottleCarbs != true && $0.value > (planned[$0.key] ?? 0) + 0.001 }
    }

    /// Foods logged in this loop that may hold carbs, sodium or caffeine the totals don't have.
    public func incompleteFoods(inLoop loop: Int) -> [String] {
        Set(log.entries(inLoop: loop).map(\.foodID)).compactMap { foods[$0] }
            .filter(\.needsNutrition).map(\.name).sorted()
    }

    public func nextCaffeine(after date: Date) -> CaffeineTime? { plan.caffeine.filter { $0.at > date }.min { $0.at < $1.at } }

    /// "2 × Gel + Banana", in a steady order. The number never wraps away from its food.
    public func names(_ amounts: [UUID: Double]) -> String {
        let water = amounts[Food.water.id].map { [Self.waterText($0)] } ?? []
        return (amounts.compactMap { id, n in id == Food.water.id ? nil : foods[id].map { ($0.name, n) } }.sorted { $0.0 < $1.0 }
            .map { $0.1 == 1 ? $0.0 : "\($0.1.formatted(.number.precision(.fractionLength(0...2))))\u{a0}×\u{a0}\($0.0)" } + water).joined(separator: " + ")
    }

    private static func waterText(_ ounces: Double) -> String {
        Nutrient.fluids.text(ounces * FluidUnit.millilitersPerOunce, mayBeMore: false).replacingOccurrences(of: " ", with: "\u{a0}") + "\u{a0}water"
    }

    // MARK: Quick checks at the stop

    public mutating func logWater(milliliters: Double, loop: Int, by person: String, device: String, at date: Date) {
        foods[Food.water.id] = .water
        log.log(Food.water.id, amount: milliliters / FluidUnit.millilitersPerOunce, loop: loop, by: person, device: device, at: date)
    }

    /// A bottle: water and whatever was mixed into it, taken back with one Undo.
    public mutating func logBottle(_ mixed: [UUID: Double], milliliters: Double, loop: Int, by person: String, device: String, at date: Date) {
        var amounts = mixed
        if milliliters > 0 { foods[Food.water.id] = .water; amounts[Food.water.id] = milliliters / FluidUnit.millilitersPerOunce }
        logTogether(amounts, loop: loop, by: person, device: device, at: date)
    }

    public func feelings(inLoop loop: Int) -> Set<Feeling> { Set(log.notes(inLoop: loop).flatMap(\.feelings)) }

    /// One tap turns a feeling on, another turns it off. Anything typed in the same note is kept.
    public mutating func toggle(_ feeling: Feeling, inLoop loop: Int, by person: String, device: String, at date: Date) {
        let having = log.notes(inLoop: loop).filter { $0.feelings.contains(feeling) }
        if having.isEmpty { log.addNote("", feelings: [feeling], loop: loop, by: person, device: device, at: date) }
        for note in having {
            log.deleteNote(note.id, device: device)
            log.addNote(note.text, feelings: note.feelings.filter { $0 != feeling }, loop: loop, by: note.by, device: device, at: note.at)
        }
    }

    /// The food with this name, or a new one whose nutrition can be filled in later.
    public func food(named name: String) -> Food {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return foods.values.first { $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame } ?? Food(name: name)
    }
}
