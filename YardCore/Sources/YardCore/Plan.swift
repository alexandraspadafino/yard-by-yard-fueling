import Foundation

public struct Town: Codable, Equatable, Sendable {
    public var name: String
    /// nil when the town couldn't be looked up, for example with no signal.
    public var latitude, longitude: Double?
    /// Such as "America/New_York".
    public var timeZone: String?
    public init(name: String, latitude: Double? = nil, longitude: Double? = nil, timeZone: String? = nil) {
        self.name = name; self.latitude = latitude; self.longitude = longitude; self.timeZone = timeZone
    }
}

public enum RaceFormat: Codable, Equatable, Sendable {
    case distance(meters: Double)
    case fixedTime
    case backyard
}

public enum Tracking: Codable, Equatable, Sendable {
    case loop
    case aidStation
    case time(hours: Double)
    /// Shown as one total, with goals and schedules by the hour.
    case noSplit

    /// What one section is called on screen.
    public var section: String {
        switch self {
        case .loop: "loop"
        case .aidStation: "stop"
        case .time, .noSplit: "hour"
        }
    }
}

public struct Race: Codable, Equatable, Identifiable, Sendable {
    public static let backyardLoopMeters = 4.17 * 1609.344

    public let id: UUID
    public var name: String
    public var scheduledStart: Date
    public var actualStart: Date?
    public var endedAt: Date?
    /// Distance covered, confirmed when the race ends.
    public var finishedMeters: Double?
    public var format: RaceFormat
    public var tracking: Tracking
    public var loopMeters: Double?
    /// How distances are shown.
    public var unit: DistanceUnit
    public var town: Town?
    /// Remind when nothing has been logged for this long. nil is off.
    public var reminderAfter: TimeInterval?
    /// How long a fixed-time race lasts, and a distance race's target and cut-off, in seconds from the start.
    public var length, target, cutoff: TimeInterval?

    public init(id: UUID = UUID(), name: String, scheduledStart: Date, format: RaceFormat, tracking: Tracking,
                loopMeters: Double? = nil, unit: DistanceUnit = .miles, town: Town? = nil, reminderAfter: TimeInterval? = nil) {
        self.id = id; self.name = name; self.scheduledStart = scheduledStart; self.format = format
        self.tracking = tracking; self.loopMeters = loopMeters ?? (format == .backyard ? Self.backyardLoopMeters : nil)
        self.unit = unit; self.town = town; self.reminderAfter = reminderAfter
    }

    public var start: Date { actualStart ?? scheduledStart }

    /// Length of a section when the race clock sets it. nil when sections end with "Athlete is in".
    /// With no split, goals and schedules work by the hour.
    public var fixedSection: TimeInterval? {
        switch tracking {
        case .time(let hours): max(hours, 0.25) * 3600
        case .noSplit: 3600
        case .loop, .aidStation: format == .backyard ? 3600 : nil
        }
    }

    /// True when sections change by themselves, so the screen shows "Log food" instead of "Athlete is in".
    public var advancesByClock: Bool {
        switch tracking {
        case .time, .noSplit: true
        case .loop, .aidStation: false
        }
    }
}

public struct LoopTarget: Codable, Equatable, Sendable {
    public var startingLoop: Int
    public var goal: LoopGoal
    public init(startingLoop: Int = 2, goal: LoopGoal) { self.startingLoop = startingLoop; self.goal = goal }
}

public enum Amount: Codable, Equatable, Sendable {
    case servings(Double)
    /// For example 200 mg of sodium. Turned into servings using the food's label.
    case nutrient(Nutrient, Double)

    /// nil when the food's label doesn't list that nutrient.
    public func servings(of food: Food) -> Double? {
        switch self {
        case .servings(let n): return n
        case .nutrient(let nutrient, let amount):
            guard let each = food.label[nutrient], each > 0 else { return nil }
            return amount / each
        }
    }
}

public enum Frequency: Codable, Equatable, Sendable {
    /// Hour 2 begins one hour after the start, so in a backyard race hours and loops line up.
    case everyHours(Double, startingHour: Double)
    case everyLoops(Int, startingLoop: Int)
    case onlyLoops(Set<Int>)
}

public struct ScheduledItem: Codable, Equatable, Identifiable, Sendable {
    public enum Place: String, Codable, Sendable { case atStop, carried }
    public let id: UUID
    public var foodID: UUID
    public var amount: Amount
    public var frequency: Frequency
    public var place: Place
    public init(id: UUID = UUID(), foodID: UUID, amount: Amount, frequency: Frequency, place: Place) {
        self.id = id; self.foodID = foodID; self.amount = amount; self.frequency = frequency; self.place = place
    }
}

public struct CaffeineTime: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var at: Date
    public var foodID: UUID
    public var servings: Double
    public init(id: UUID = UUID(), at: Date, foodID: UUID, servings: Double) {
        self.id = id; self.at = at; self.foodID = foodID; self.servings = servings
    }
}

public struct FuelingPlan: Codable, Equatable, Sendable {
    public var targets: [LoopTarget]
    public var scheduled: [ScheduledItem]
    public var caffeine: [CaffeineTime]
    /// The water that goes out on every loop, in milliliters. nil until someone says how big the bottle is.
    public var bottle: Double?

    public init(targets: [LoopTarget] = [], scheduled: [ScheduledItem] = [], caffeine: [CaffeineTime] = [], bottle: Double? = nil) {
        self.bottle = bottle
        self.targets = targets; self.scheduled = scheduled; self.caffeine = caffeine
    }

    /// nil on loop 1: nothing is planned until the athlete comes in from it.
    public func goal(forLoop loop: Int) -> LoopGoal? {
        guard loop >= 2 else { return nil }
        return targets.filter { $0.startingLoop <= loop }.max { $0.startingLoop < $1.startingLoop }?.goal
    }

    /// The race can't start without goals from loop 2. The schedule and caffeine may be left empty.
    public var isReady: Bool {
        guard let first = goal(forLoop: 2) else { return false }
        return ([first] + targets.map(\.goal)).allSatisfy(\.isValid)
    }
}
