import Foundation

public enum DistanceUnit: String, Codable, CaseIterable, Sendable {
    case miles, kilometers
    public var meters: Double { self == .miles ? 1609.344 : 1000 }
}

/// The answers to the race questions so far. Saved as they are typed, so closing the app loses nothing.
public struct RaceDraft: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable { case distance, fixedTime, backyard }

    public var step = 1
    public var name = ""
    /// The date and time on the clock at the race, whatever time zone the phone is in now.
    public var start: DateComponents
    public var town = ""
    public var foundTown: Town?
    public var kind: Kind?
    public private(set) var unit = DistanceUnit.miles
    public var raceDistance: Double?
    public var loopDistance: Double?
    /// Hours. Fixed-time races need a length. A target and a cut-off are optional, and only for distance races.
    public var raceHours, targetHours, cutoffHours: Double?
    /// How long a loop usually takes, for showing goals by the hour when loops have no fixed length.
    public var loopMinutes: Double?
    /// This race's own copy of the athlete's profile.
    public var profile: AthleteProfile?
    public var tracking: Tracking?
    public var reminderAfter: TimeInterval?

    // Optional, so answers saved before foods existed still open.
    private var addedFoods: [Food]?
    public var foods: [Food] {
        get { addedFoods ?? [] }
        set { addedFoods = newValue }
    }

    /// Goals for each loop from loop 2. Empty until the athlete sets them, because the app never recommends a number.
    public var carbGoal, sodiumGoal: Double?
    /// Milliliters, and optional.
    public var fluidGoal: Double?
    /// The size of the bottle carried on every loop, in milliliters.
    public var bottle: Double?
    public var laterTarget: LoopTarget?
    /// Goal changes made during the race. Each starts at the loop after the one the athlete was on, so logged loops keep their goals.
    public var raceGoalChanges: [LoopTarget]?

    public var goal: LoopGoal? {
        guard let carbGoal, let sodiumGoal else { return nil }
        let goal = LoopGoal(carbs: carbGoal, sodium: sodiumGoal, fluids: fluidGoal)
        return goal.isValid ? goal : nil
    }

    private var scheduledItems: [ScheduledItem]?
    public var scheduled: [ScheduledItem] {
        get { scheduledItems ?? [] }
        set { scheduledItems = newValue }
    }
    private var caffeinePicks: [CaffeinePick]?
    public var caffeine: [CaffeinePick] {
        get { caffeinePicks ?? [] }
        set { caffeinePicks = newValue }
    }

    public init(start: DateComponents) { self.start = start }

    public mutating func choose(_ new: Kind) {
        guard new != kind else { return }
        if new == .backyard {
            // The race sets the loops, so there's nothing to ask. 45 minutes reminds before the loop closes.
            loopDistance = backyardLoop; tracking = .loop; reminderAfter = 2700
        } else {
            if kind == .backyard { loopDistance = nil }
            // A different kind of race is likely tracked differently, so the question suggests again.
            tracking = nil
            if kind == .backyard || kind == nil { reminderAfter = 3600 }
        }
        kind = new
    }

    public mutating func use(_ new: DistanceUnit) {
        guard new != unit else { return }
        func convert(_ x: Double?) -> Double? { x.map { ($0 * unit.meters / new.meters * 100).rounded() / 100 } }
        let wasBackyardLoop = kind == .backyard && loopDistance == backyardLoop
        (raceDistance, loopDistance) = (convert(raceDistance), convert(loopDistance))
        unit = new
        if wasBackyardLoop { loopDistance = backyardLoop }
    }

    // MARK: Moving through the questions

    /// The questions keep the numbers they've always had, so answers saved by an older version open in the right place.
    /// 2 is now part of 1, and 7 is part of 8. A backyard race skips 4, because it's always tracked by loop.
    public var questions: [Int] { kind == .backyard && tracking == .loop ? [1, 3, 5, 6, 8] : [1, 3, 4, 5, 6, 8] }
    public static let review = 9
    public var question: Int { step >= Self.review ? Self.review : step == 2 ? 1 : step == 7 ? 8 : max(1, step) }
    public func question(after step: Int) -> Int { questions.first { $0 > step } ?? Self.review }
    public func question(before step: Int) -> Int? { questions.last { $0 < step } }

    /// Loops can only be tracked when the race has them.
    public var hasLoops: Bool { (loopDistance ?? 0) > 0 }
    /// Picks the likely choice before the athlete sees the question, and drops one that no longer fits.
    public mutating func suggestTracking() {
        if tracking == nil || (tracking == .loop && !hasLoops) { tracking = hasLoops ? .loop : .aidStation }
        if reminderAfter == nil, kind == nil { reminderAfter = 3600 }
    }

    // MARK: Goals by the hour

    /// Hours in one section, for turning goals into hourly amounts. nil until the athlete says how long a loop takes.
    public var sectionHours: Double? {
        switch tracking {
        case .time(let hours): max(hours, 0.25)
        case .noSplit: 1
        default: kind == .backyard ? 1 : loopMinutes.flatMap { $0 > 0 && $0 <= 6000 ? $0 / 60 : nil }
        }
    }
    public var needsLoopTime: Bool { kind != .backyard && (tracking == .loop || tracking == .aidStation) }

    // MARK: Caffeine

    /// Milligrams in one planned dose. nil when the label doesn't list it.
    public func caffeine(in pick: CaffeinePick) -> Double? { foods.first { $0.id == pick.foodID }?.label[.caffeine].map { $0 * pick.servings } }

    /// The most planned caffeine in any 24 hours.
    public func mostCaffeineInADay(phone: TimeZone = .current) -> Double {
        let doses = caffeine.compactMap { p in date(of: p, phone: phone).map { ($0, caffeine(in: p) ?? 0) } }
        return doses.map { first in doses.filter { $0.0 >= first.0 && $0.0 < first.0.addingTimeInterval(86400) }.reduce(0) { $0 + $1.1 } }.max() ?? 0
    }

    /// The last day the race could still be going, counted from race day. Backyards have no set end, so they get five days.
    public func lastDay(phone: TimeZone = .current) -> Int {
        let hours: Double = switch kind {
        case .fixedTime: raceHours ?? 48
        // Without a cut-off, a slow walk of about 2 miles an hour.
        case .distance: cutoffHours ?? (raceDistance ?? 100) * unit.meters / 1609.344 / 2
        default: 120
        }
        guard let begins = startDate(phone: phone) else { return 6 }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone(phone: phone)
        let ends = begins.addingTimeInterval(min(max(hours, 1), 240) * 3600)
        return c.dateComponents([.day], from: c.startOfDay(for: begins), to: c.startOfDay(for: ends)).day ?? 0
    }

    private var backyardLoop: Double { unit == .miles ? 4.17 : 6.71 }

    public func isAnswered(_ step: Int) -> Bool {
        switch step {
        case 1: return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case 3:
            func hours(_ x: Double?) -> Bool { x.map { $0 > 0 && $0 <= 1000 } ?? true }
            return isKindAnswered && hours(targetHours) && hours(cutoffHours) && (kind != .fixedTime || (raceHours != nil && hours(raceHours)))
        case 4: return tracking != nil
        case 5: return !foods.isEmpty
        case 6: return goal != nil && (laterTarget.map { $0.goal.isValid && $0.startingLoop >= 3 } ?? true)
        case 7: return caffeine.allSatisfy { !isTooEarly($0) }
        case 8: return isAnswered(7) && scheduled.allSatisfy { item in foods.first { $0.id == item.foodID }.flatMap(item.amount.servings) != nil }
        default: return true
        }
    }

    /// Without the length of a fixed-time race, which races set up in older versions don't have.
    private var isKindAnswered: Bool {
        func valid(_ x: Double?) -> Bool { x.map { $0 > 0 && $0 <= 10_000 } ?? false }
        // A distance race may have no loops at all, such as a point-to-point course.
        return kind == .distance ? valid(raceDistance) && (loopDistance == nil || valid(loopDistance)) : kind != nil && valid(loopDistance)
    }

    public func race(phoneTimeZone: TimeZone = .current) -> Race? {
        guard isAnswered(1), isKindAnswered, let kind, let tracking else { return nil }
        guard let date = startDate(phone: phoneTimeZone) else { return nil }
        let typedTown = town.trimmingCharacters(in: .whitespacesAndNewlines)
        let format: RaceFormat = switch kind {
        case .distance: .distance(meters: raceDistance! * unit.meters)
        case .fixedTime: .fixedTime
        case .backyard: .backyard
        }
        var race = Race(name: name.trimmingCharacters(in: .whitespacesAndNewlines), scheduledStart: date, format: format, tracking: tracking,
                    loopMeters: loopDistance.map { $0 * unit.meters }, unit: unit,
                    town: typedTown.isEmpty ? nil : foundTown ?? Town(name: typedTown), reminderAfter: reminderAfter)
        race.length = kind == .fixedTime ? raceHours.map { $0 * 3600 } : nil
        race.target = kind == .distance ? targetHours.map { $0 * 3600 } : nil
        race.cutoff = kind == .distance ? cutoffHours.map { $0 * 3600 } : nil
        return race
    }
}
