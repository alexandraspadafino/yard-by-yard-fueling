import Foundation

extension Race {
    public var timeZone: TimeZone { town?.timeZone.flatMap(TimeZone.init(identifier:)) ?? .current }

    /// The sun at the race's town. Without a found town, sunrise is about 6:45 AM and sunset 5:30 PM on the race's clock.
    public func sunClock(at date: Date) -> SunClock {
        if let latitude = town?.latitude, let longitude = town?.longitude { return SunClock(at: date, latitude: latitude, longitude: longitude) }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        let minute = Double(c.component(.hour, from: date) * 60 + c.component(.minute, from: date))
        return SunClock(minutes: (minute - 727).remainder(dividingBy: 1440), halfDay: 322)
    }
}

extension Amount {
    /// One step more or less. Never drops to 0; removing an item is its own button.
    public func nudged(_ steps: Double) -> Amount {
        func move(_ n: Double, _ step: Double) -> Double { steps < 0 && n <= step ? n : max(step, n + steps * step) }
        switch self {
        case .servings(let n): return .servings(min(50, move(n, 1)))
        case .nutrient(let nutrient, let n): return .nutrient(nutrient, move(n, nutrient == .carbs ? 5 : 50))
        }
    }
}

extension RaceBook {
    public mutating func start(at date: Date) {
        if race.actualStart == nil { race.actualStart = date }
    }

    /// Refuses a start in the future or after the first arrival.
    @discardableResult
    public mutating func fixStart(to date: Date, now: Date) -> Bool {
        guard race.actualStart != nil, date <= now else { return false }
        if let first = log.arrivals[1], !first.isUndone, date >= first.at { return false }
        race.actualStart = date
        return true
    }

    /// Only while nothing has happened yet, so a started race can't lose its place.
    public var canCancelStart: Bool { race.actualStart != nil && log.currentLoop == 1 && !log.entries.values.contains { !$0.isDeleted } }

    public mutating func cancelStart() { if canCancelStart { race.actualStart = nil } }

    /// Takes in changes made to the setup answers. The log is never touched.
    public mutating func apply(_ draft: RaceDraft, phone: TimeZone = .current) {
        if race.actualStart == nil, let new = draft.race(phoneTimeZone: phone) {
            race = Race(id: race.id, name: new.name, scheduledStart: new.scheduledStart, format: new.format, tracking: new.tracking,
                        loopMeters: new.loopMeters, unit: new.unit, town: new.town, reminderAfter: new.reminderAfter)
        }
        plan = draft.plan(phone: phone)
        // A deleted food that was already eaten still counts in the totals. It's just never suggested again.
        let eaten = Set(log.entries.values.map(\.foodID))
        var kept = foods.filter { eaten.contains($0.key) }
        for id in kept.keys { kept[id]?.canSuggest = false }
        foods = kept.merging(draft.foods.map { ($0.id, $0) }) { $1 }
    }

    /// True when something in the plan can't be placed yet, because this loop's times aren't known.
    public func hasUnplacedItems(inLoop loop: Int) -> Bool {
        loop >= 2 && window(forLoop: loop) == nil && (!plan.caffeine.isEmpty || plan.scheduled.contains { if case .everyHours = $0.frequency { true } else { false } })
    }
}
