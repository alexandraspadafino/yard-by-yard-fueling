import Foundation

/// Something the plan calls for in one loop.
public struct DueItem: Equatable, Sendable {
    public let foodID: UUID
    /// nil when it is planned by macro and the food's label doesn't list that macro.
    public let servings: Double?
    public let place: ScheduledItem.Place
    public let isCaffeine: Bool
}

/// One race with its foods, plan and log, and everything the race screens need worked out from them.
public struct RaceBook: Codable, Equatable, Identifiable, Sendable {
    public var race: Race
    public var foods: [UUID: Food]
    public var plan: FuelingPlan
    public var log: RaceLog
    public var id: UUID { race.id }

    public init(race: Race, foods: [Food] = [], plan: FuelingPlan = FuelingPlan(), log: RaceLog = RaceLog()) {
        self.race = race; self.plan = plan; self.log = log
        self.foods = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    }

    // MARK: Loops and time

    public func currentLoop(at now: Date) -> Int {
        guard race.advancesByClock, let length = race.fixedSection else { return log.currentLoop }
        return max(1, Int(now.timeIntervalSince(race.start) / length) + 1)
    }

    /// The race time a loop's handout covers, in seconds from the start. nil for loop 1, or a loop not reached yet.
    /// Without a fixed length, each handout begins where the last one was expected to end. A loop that runs
    /// long or short therefore never skips an hourly item or sends it twice.
    public func window(forLoop loop: Int) -> Range<TimeInterval>? {
        guard loop >= 2 else { return nil }
        if let length = race.fixedSection { return Double(loop - 1) * length ..< Double(loop) * length }
        guard loop <= log.currentLoop else { return nil }
        var starts: [TimeInterval] = [0]
        for n in 1..<loop {
            guard let arrival = log.arrivals[n] else { return nil }
            starts.append(max(starts[n - 1], arrival.at.timeIntervalSince(race.start)))
        }
        var from = starts[1], to = from
        for n in 1..<loop {
            from = n == 1 ? starts[1] : to
            let recent = (max(1, n - 2)...n).map { starts[$0] - starts[$0 - 1] }
            to = max(from, starts[n] + recent.reduce(0, +) / Double(recent.count))
        }
        return from..<to
    }

    // MARK: The plan for a loop

    public func due(inLoop loop: Int) -> [DueItem] { due(inLoop: loop, window: window(forLoop: loop)) }

    /// For looking at the plan before the race. When loops have no fixed length, the athlete's usual loop time stands in for it.
    public func planned(inLoop loop: Int, usualLength: TimeInterval?) -> [DueItem] {
        let length = race.fixedSection ?? usualLength
        return due(inLoop: loop, window: length.map { Double(loop - 1) * $0 ..< Double(loop) * $0 })
    }

    private func due(inLoop loop: Int, window: Range<TimeInterval>?) -> [DueItem] {
        guard loop >= 2 else { return [] }
        var items: [DueItem] = []
        for item in plan.scheduled {
            let times = Self.times(item.frequency, loop: loop, window: window)
            guard times > 0, let food = foods[item.foodID] else { continue }
            items.append(DueItem(foodID: food.id, servings: item.amount.servings(of: food).map { $0 * Double(times) },
                                 place: item.place, isCaffeine: false))
        }
        for item in plan.caffeine.sorted(by: { $0.at < $1.at }) {
            guard let window, window.contains(item.at.timeIntervalSince(race.start)), foods[item.foodID] != nil else { continue }
            items.append(DueItem(foodID: item.foodID, servings: item.servings, place: .atStop, isCaffeine: true))
        }
        return items
    }

    private static func times(_ frequency: Frequency, loop: Int, window: Range<TimeInterval>?) -> Int {
        switch frequency {
        case .onlyLoops(let loops): return loops.contains(loop) ? 1 : 0
        case .everyLoops(let n, let first):
            let first = max(2, first)
            return n >= 1 && loop >= first && (loop - first) % n == 0 ? 1 : 0
        case .everyHours(let n, let hour):
            guard let window, n > 0, n.isFinite else { return 0 }
            let first = (max(2, hour) - 1) * 3600, step = n * 3600
            // How many of first, first + step, ... fall before t. The small allowance absorbs rounding.
            func before(_ t: TimeInterval) -> Int { max(0, Int(((t - first) / step - 1e-9).rounded(.up))) }
            return before(window.upperBound) - before(window.lowerBound)
        }
    }

    /// What is due and not logged yet. Logged servings of the same food count toward it.
    public func stillDue(inLoop loop: Int) -> [DueItem] {
        var logged: [UUID: Double] = [:]
        for entry in log.entries(inLoop: loop) { logged[entry.foodID, default: 0] += entry.amount }
        return due(inLoop: loop).compactMap { item in
            guard let servings = item.servings else { return item }
            let used = min(servings, logged[item.foodID] ?? 0)
            logged[item.foodID, default: 0] -= used
            guard servings - used > 0.001 else { return nil }
            return DueItem(foodID: item.foodID, servings: servings - used, place: item.place, isCaffeine: item.isCaffeine)
        }
    }

    /// Carb powder and electrolytes from the schedule, for the crew to put in this loop's bottle.
    public func dueInBottle(inLoop loop: Int) -> [DueItem] { stillDue(inLoop: loop).filter { !$0.isCaffeine && foods[$0.foodID]?.goesInBottle == true } }
    /// Everything else on the schedule, such as caffeine and pills.
    public func dueToCarry(inLoop loop: Int) -> [DueItem] { stillDue(inLoop: loop).filter { $0.isCaffeine || foods[$0.foodID]?.goesInBottle != true } }
    /// Nothing from the schedule goes in this loop's bottle, and nothing has gone in already.
    public func hasPlainBottle(inLoop loop: Int) -> Bool {
        dueInBottle(inLoop: loop).isEmpty && !amounts(log.entries(inLoop: loop)).contains { $0.value > 0 && foods[$0.key]?.goesInBottle == true }
    }
    /// Water goes out on every loop from loop 2. True until a bottle's worth is logged.
    public func needsBottle(inLoop loop: Int) -> Bool {
        guard loop >= 2 else { return false }
        let ounces = amounts(log.entries(inLoop: loop))[Food.water.id] ?? 0
        return ounces * FluidUnit.millilitersPerOunce < (plan.bottle ?? 1) - 0.5
    }

    // MARK: Suggestions

    /// Logged so far, plus what is still to come from the schedule. Carb powder's carbs aren't in it, so food alone has to reach the carb goal.
    public func covered(inLoop loop: Int) -> Nutrients {
        stillDue(inLoop: loop).reduce(log.total(inLoop: loop, foods: foods).nutrients) { sum, item in
            guard let servings = item.servings, let food = foods[item.foodID] else { return sum }
            return sum + food.towardGoals * servings
        }
    }

    public func suggestions(forLoop loop: Int) -> [Suggestion] {
        guard let goal = plan.goal(forLoop: loop) else { return [] }
        let recent: [[UUID: Int]] = (1...3).filter { loop - $0 >= 2 }.map { back in
            log.entries(inLoop: loop - back).reduce(into: [:]) { eaten, entry in
                if foods[entry.foodID]?.canSuggest == true { eaten[entry.foodID, default: 0] += Int(entry.amount.rounded(.up)) }
            }
        }
        // How the athlete feels, from this stop's notes, or else the last break's.
        let prefers = [loop, loop - 1].map { Set(log.notes(inLoop: $0).flatMap(\.feelings)).intersection(Feeling.steering) }.first { !$0.isEmpty } ?? []
        return Suggester.suggest(foods: Array(foods.values), goal: goal, covered: covered(inLoop: loop), recent: recent, prefers: prefers)
    }
}
