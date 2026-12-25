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
    public var laterTarget: LoopTarget?
    /// Goal changes made during the race. Each starts at the loop after the one the athlete was on, so logged loops keep their goals.
    public var raceGoalChanges: [LoopTarget]?

    public var goal: LoopGoal? {
        guard let carbGoal, let sodiumGoal else { return nil }
        let goal = LoopGoal(carbs: carbGoal, sodium: sodiumGoal)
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
        if new == .backyard { loopDistance = backyardLoop } else if kind == .backyard { loopDistance = nil }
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

    private var backyardLoop: Double { unit == .miles ? 4.17 : 6.71 }

    public func isAnswered(_ step: Int) -> Bool {
        func valid(_ x: Double?) -> Bool { x.map { $0 > 0 && $0 <= 10_000 } ?? false }
        switch step {
        case 1: return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case 3:
            guard let kind else { return false }
            // A distance race may have no loops at all, such as a point-to-point course.
            return kind == .distance ? valid(raceDistance) && (loopDistance == nil || valid(loopDistance)) : valid(loopDistance)
        case 4: return tracking != nil
        case 5: return !foods.isEmpty
        case 6: return goal != nil
        case 7: return caffeine.allSatisfy { !isTooEarly($0) }
        case 8: return isAnswered(7) && scheduled.allSatisfy { item in foods.first { $0.id == item.foodID }.flatMap(item.amount.servings) != nil }
        default: return true
        }
    }

    public func race(phoneTimeZone: TimeZone = .current) -> Race? {
        guard (1...4).allSatisfy(isAnswered), let kind, let tracking else { return nil }
        guard let date = startDate(phone: phoneTimeZone) else { return nil }
        let typedTown = town.trimmingCharacters(in: .whitespacesAndNewlines)
        let format: RaceFormat = switch kind {
        case .distance: .distance(meters: raceDistance! * unit.meters)
        case .fixedTime: .fixedTime
        case .backyard: .backyard
        }
        return Race(name: name.trimmingCharacters(in: .whitespacesAndNewlines), scheduledStart: date, format: format, tracking: tracking,
                    loopMeters: loopDistance.map { $0 * unit.meters }, unit: unit,
                    town: typedTown.isEmpty ? nil : foundTown ?? Town(name: typedTown), reminderAfter: reminderAfter)
    }
}
