import Foundation

public struct ChartRow: Equatable, Sendable {
    public let loop: Int
    public let amount: Double
    /// Only carbs, sodium and fluids have goals.
    public let goal: Double?
    /// Some food's label didn't list this, so the real amount could be higher.
    public let mayBeMore: Bool
}

extension Nutrient {
    public var unit: String {
        switch self {
        case .carbs: "g"
        case .calories: ""
        case .fluids: FluidUnit.current.title
        default: "mg"
        }
    }

    /// "200 mg", "200+ mg" when some food's label didn't list it, or "Not listed" when none of them did.
    public func text(_ amount: Double, mayBeMore: Bool, withUnit: Bool = true) -> String {
        if mayBeMore, amount == 0 { return "Not listed" }
        let amount = self == .fluids ? FluidUnit.current.shown(amount) : amount
        return amount.formatted(.number.precision(.fractionLength(0))) + (mayBeMore ? "+" : "") + (withUnit && !unit.isEmpty ? " " + unit : "")
    }
}

extension RaceBook {
    public var hasEnded: Bool { race.endedAt != nil }

    /// Loops the athlete has come in from. nil when the clock moves sections on, because then it isn't a count of anything run.
    public var loopsFinished: Int? { race.advancesByClock ? nil : log.currentLoop - 1 }

    /// The last loop worth showing: the current one, or a later one if something was logged there.
    public func lastLoop(at now: Date) -> Int {
        // An ended race that stopped exactly on the hour hasn't begun the next one.
        let at = race.endedAt.map { min(now, $0.addingTimeInterval(-1)) } ?? now
        let logged = log.entries.values.filter { !$0.isDeleted }.map(\.loop).max() ?? 1
        // After the race, the loop that would have come next only counts if something was logged for it.
        let current = hasEnded && !race.advancesByClock ? max(1, log.currentLoop - 1) : currentLoop(at: at)
        return max(1, current, logged)
    }

    /// Loop 1 has no plan, so it's shown only if something was logged on it.
    public func chart(_ nutrient: Nutrient, at now: Date) -> [ChartRow] {
        (1...lastLoop(at: now)).compactMap { loop in
            if loop == 1, log.entries(inLoop: 1).isEmpty { return nil }
            let total = log.total(inLoop: loop, foods: foods), goal = plan.goal(forLoop: loop)
            return ChartRow(loop: loop, amount: total.nutrients[nutrient], goal: nutrient == .carbs ? goal?.carbs : nutrient == .sodium ? goal?.sodium : nutrient == .fluids ? goal?.fluids : nil,
                            mayBeMore: mayBeMore(nutrient, total.missing[nutrient]))
        }
    }

    /// A sodium pill that doesn't list carbs isn't a gap in the carbs, the same as on the race screen.
    public func mayBeMore(_ nutrient: Nutrient, _ missing: Set<UUID>?) -> Bool {
        (missing ?? []).contains { id in
            // Solid food not listing fluids isn't a gap either.
            if nutrient == .fluids { return foods[id].map { $0.isDrink == true } ?? true }
            guard nutrient == .carbs || nutrient == .sodium, let food = foods[id] else { return true }
            return food.canSuggest || food.label == NutritionLabel()
        }
    }

    /// Carbs logged from the bottle, such as carb powder, which are shown on their own.
    public func bottleCarbs(inLoop loop: Int) -> Double { bottleCarbs(amounts(log.entries(inLoop: loop))) }
    public func bottleCarbs(_ amounts: [UUID: Double]) -> Double {
        amounts.reduce(0) { sum, item in sum + (foods[item.key].map { $0.isBottleCarbs ? $0.label.known.carbs : 0 } ?? 0) * item.value }
    }
    public func raceBottleCarbs() -> Double { Set(log.entries.values.map(\.loop)).reduce(0) { $0 + bottleCarbs(inLoop: $1) } }

    public func raceTotal() -> (nutrients: Nutrients, missing: Set<Nutrient>) {
        var sum = Nutrients(), missing = Set<Nutrient>()
        for loop in Set(log.entries.values.map(\.loop)) {
            let total = log.total(inLoop: loop, foods: foods)
            sum = sum + total.nutrients
            missing.formUnion(total.missing.filter { mayBeMore($0.key, $0.value) }.keys)
        }
        return (sum, missing)
    }

    /// How many loops reached the carb goal, within the same 10 g that counts as a match in the suggestions. nil when no loop had a goal.
    public func carbGoalsMet(at now: Date) -> (met: Int, of: Int)? {
        let rows = chart(.carbs, at: now).filter { $0.goal != nil }
        return rows.isEmpty ? nil : (rows.filter { $0.amount >= $0.goal! - Suggester.carbRange }.count, rows.count)
    }

    /// How long the race lasted, or has lasted so far.
    public func duration(at now: Date) -> TimeInterval {
        race.actualStart.map { max(0, (race.endedAt ?? now).timeIntervalSince($0)) } ?? 0
    }

    /// nil for the first minutes, when dividing would give nonsense.
    public func perHour(at now: Date) -> Nutrients? {
        let hours = duration(at: now) / 3600
        return hours >= 0.25 ? raceTotal().nutrients * (1 / hours) : nil
    }

    /// Filled in on the End race page for the athlete to correct. nil when the app has no way to know.
    public var expectedMeters: Double? {
        guard let loops = loopsFinished, race.tracking == .loop, let each = race.loopMeters else { return nil }
        let run = Double(loops) * each
        if case .distance(let whole) = race.format { return min(run, whole) }
        return run
    }

    /// Refuses an end before the start or the last arrival, or in the future.
    @discardableResult
    public mutating func end(at date: Date, meters: Double?, now: Date) -> Bool {
        guard race.actualStart != nil, date > race.start, date <= now else { return false }
        if let last = log.arrivals.values.filter({ !$0.isUndone }).map(\.at).max(), date < last { return false }
        race.endedAt = date
        race.finishedMeters = meters
        return true
    }

    public mutating func reopen() { race.endedAt = nil }
}
