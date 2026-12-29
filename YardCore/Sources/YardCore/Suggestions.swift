import Foundation

public struct LoopGoal: Codable, Equatable, Sendable {
    public var carbs, sodium: Double
    /// Milliliters. nil when the athlete didn't set one. Suggestions don't use it.
    public var fluids: Double?
    public init(carbs: Double, sodium: Double, fluids: Double? = nil) { self.carbs = carbs; self.sodium = sodium; self.fluids = fluids }
    /// Only catches typing mistakes. It says nothing about how much anyone should have.
    public var isValid: Bool { carbs > 0 && carbs <= 1000 && sodium >= 0 && sodium <= 10_000 && (fluids.map { $0 > 0 && $0 <= 10_000 } ?? true) }
}

public struct Suggestion: Equatable, Sendable {
    /// Servings of each food.
    public let servings: [UUID: Int]
    /// What these foods add. The screen adds what is logged and scheduled to show the loop total.
    public let adds: Nutrients
    /// False when shown only because too few combinations match. Labeled "Next closest to the goals".
    public let meetsGoals: Bool
}

public enum Suggester {
    static let maxItems = 4
    static let carbRange = 10.0

    static func sodiumRange(_ goal: Double) -> Double { max(75, goal * 0.15) }

    /// Combinations of the athlete's own foods that bring the loop close to the athlete's own goals, best first.
    /// - Parameters:
    ///   - covered: already logged this loop, plus scheduled items still to come.
    ///   - recent: foods eaten in the last three loops, newest first.
    /// Anything with a real dose of caffeine is left out, drinks such as cola too. It comes up only at the athlete's caffeine times. A trace is fine.
    /// So are foods whose label doesn't list carbs, because the app can't tell if they fit.
    /// - Parameter prefers: how the athlete feels. Salty favors more sodium for the carbs, sweet favors less, and nausea favors one or two small items.
    ///   Each food's saltiness comes from its label, so it's an estimate.
    public static func suggest(foods: [Food], goal: LoopGoal, covered: Nutrients, recent: [[UUID: Int]] = [], prefers: Set<Feeling> = [], limit: Int = 9) -> [Suggestion] {
        let carbsNeeded = goal.carbs - covered.carbs, sodiumNeeded = goal.sodium - covered.sodium
        guard carbsNeeded >= 8, limit > 0 else { return [] }
        let maxItems = prefers.contains(.nausea) ? 2 : Self.maxItems
        let nauseous = prefers.contains(.nausea)
        let eatenLast = recent.first.map { Set($0.keys) } ?? []
        let pool = foods.filter { $0.isSuggested && ($0.label[.carbs] ?? 0) > 0 }
            .sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
        let favorites = Set(pool.filter(\.isFavorite).map(\.id))
        let tired = recent.count > 1 ? Set(recent[0].keys).intersection(recent[1].keys) : []

        struct Option { var servings: [UUID: Int]; var adds: Nutrients; var score: Double; var meets: Bool }
        var options: [Option] = []
        // With nausea, one or two small items may not reach the goal. The closest is still better than nothing.
        var fallsShort: [Option] = []

        func build(_ index: Int, _ servings: [UUID: Int], _ sum: Nutrients, _ count: Int) {
            guard sum.carbs <= carbsNeeded + carbRange else { return }
            if index == pool.count {
                let reaches = abs(sum.carbs - carbsNeeded) <= carbRange
                guard count > 0, reaches || nauseous, servings != recent.first else { return }
                let sodiumOff = abs(sum.sodium - sodiumNeeded)
                let meets = reaches && sodiumOff <= sodiumRange(goal.sodium)
                var score = abs(sum.carbs - carbsNeeded) + sodiumOff / 12 + Double(count) * 2 + Double(servings.values.max() ?? 0) * 2
                let used = Set(servings.keys)
                if meets, !used.intersection(favorites).subtracting(tired).isEmpty { score -= 9 }
                if !used.intersection(tired).isEmpty { score += 9 }
                if recent.count > 1, servings == recent[1] { score += 10 }
                // Salt per gram of carbs, so a salty pretzel beats a mild gel even though both fit the carbs.
                let saltiness = min(sum.sodium / max(sum.carbs, 1), 20)
                if prefers.contains(.salty) { score -= saltiness * 3 }
                if prefers.contains(.sweet) { score += saltiness * 3 }
                if nauseous { score += Double(count) * 3; if !used.intersection(eatenLast).isEmpty { score += 9 } }
                if recent.count > 2, servings == recent[2] { score += 5 }
                let option = Option(servings: servings, adds: sum, score: score, meets: meets)
                if reaches { options.append(option) } else { fallsShort.append(option) }
                return
            }
            let food = pool[index]
            for n in 0...(min(3, maxItems - count)) {
                var next = servings
                if n > 0 { next[food.id] = n }
                build(index + 1, next, sum + food.label.known * Double(n), count + n)
            }
        }
        build(0, [:], Nutrients(), 0)
        if options.isEmpty { options = fallsShort }

        // Best first. After each pick, options that share foods with it move down, so the list isn't near copies.
        func varied(_ list: [Option], _ count: Int) -> [Option] {
            var left = list, out: [Option] = []
            while out.count < count, let i = left.indices.min(by: { left[$0].score < left[$1].score }) {
                let pick = left.remove(at: i)
                out.append(pick)
                for j in left.indices { left[j].score += 2.5 * Double(Set(left[j].servings.keys).intersection(pick.servings.keys).count) }
            }
            return out
        }
        var picks = varied(options.filter(\.meets), limit)
        if picks.count < min(3, limit) { picks += varied(options.filter { !$0.meets }, min(3, limit) - picks.count) }
        return picks.map { Suggestion(servings: $0.servings, adds: $0.adds, meetsGoals: $0.meets) }
    }
}
