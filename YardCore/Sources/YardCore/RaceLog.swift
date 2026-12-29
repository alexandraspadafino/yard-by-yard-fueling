import Foundation

/// Orders changes made on different phones without trusting their clocks.
/// The counter goes up with every change a phone makes or receives; the device ID breaks ties.
public struct Stamp: Codable, Comparable, Hashable, Sendable {
    public var counter: Int
    public var device: String
    public init(counter: Int, device: String) { self.counter = counter; self.device = device }
    public static func < (a: Stamp, b: Stamp) -> Bool {
        a.counter != b.counter ? a.counter < b.counter : a.device < b.device
    }
}

public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let loop: Int
    public let foodID: UUID
    public var amount: Double
    public let loggedAt: Date
    public let loggedBy: String
    /// Deleted entries are kept and marked, so another phone cannot bring them back.
    public var isDeleted: Bool
    public var stamp: Stamp
}

public struct Arrival: Codable, Equatable, Sendable {
    public var at: Date
    public var isUndone: Bool
    public var stamp: Stamp
}

public struct BathroomCheck: Codable, Equatable, Sendable {
    /// nil after an answer is taken back.
    public var peed: Bool?
    public var at: Date
    public var stamp: Stamp
}

/// Two entries that might be the same food logged by two people.
public struct PossibleDuplicate: Equatable, Sendable {
    public let first: Entry
    public let second: Entry
}

/// Everything logged in a race. Each phone has its own copy, and merging copies in any order gives the same result.
public struct RaceLog: Codable, Equatable, Sendable {
    public private(set) var entries: [UUID: Entry] = [:]
    /// Keyed by the loop that ended, so two "Athlete is in" taps for one arrival are one record.
    public private(set) var arrivals: [Int: Arrival] = [:]

    // Optional, so races saved before notes existed still open.
    private var savedNotes: [UUID: Note]?
    private var allNotes: [UUID: Note] { savedNotes ?? [:] }

    /// When the athlete left the stop, keyed by the loop they had come in from. Optional, so older races still open.
    private var savedDepartures: [Int: Arrival]?
    private var departures: [Int: Arrival] { savedDepartures ?? [:] }

    /// Whether the athlete peed, keyed by loop. Optional, so older races still open.
    private var savedBathroom: [Int: BathroomCheck]?

    public init() {}

    private var highestCounter: Int {
        max(savedBathroom?.values.map(\.stamp.counter).max() ?? 0, departures.values.map(\.stamp.counter).max() ?? 0, allNotes.values.map(\.stamp.counter).max() ?? 0, entries.values.map(\.stamp.counter).max() ?? 0, arrivals.values.map(\.stamp.counter).max() ?? 0)
    }

    private func nextStamp(_ device: String) -> Stamp { Stamp(counter: highestCounter + 1, device: device) }

    // MARK: Changes on this phone

    @discardableResult
    public mutating func log(_ foodID: UUID, amount: Double = 1, loop: Int, by person: String,
                             device: String, at date: Date, id: UUID = UUID()) -> UUID? {
        guard amount > 0, amount.isFinite, loop >= 1, entries[id] == nil else { return nil }
        entries[id] = Entry(id: id, loop: loop, foodID: foodID, amount: amount, loggedAt: date,
                            loggedBy: person, isDeleted: false, stamp: nextStamp(device))
        return id
    }

    @discardableResult
    public mutating func correct(_ id: UUID, amount: Double, device: String) -> Bool {
        guard amount > 0, amount.isFinite, var entry = entries[id], !entry.isDeleted else { return false }
        entry.amount = amount
        entry.stamp = nextStamp(device)
        entries[id] = entry
        return true
    }

    @discardableResult
    public mutating func delete(_ id: UUID, device: String) -> Bool {
        guard var entry = entries[id], !entry.isDeleted else { return false }
        entry.isDeleted = true
        entry.stamp = nextStamp(device)
        entries[id] = entry
        return true
    }

    /// Marks the athlete in from `loop`. The screen passes the loop it is showing, so a late second tap changes nothing.
    @discardableResult
    public mutating func athleteIsIn(from loop: Int, at date: Date, device: String) -> Bool {
        guard loop == currentLoop else { return false }
        arrivals[loop] = Arrival(at: date, isUndone: false, stamp: nextStamp(device))
        return true
    }

    @discardableResult
    public mutating func undoArrival(from loop: Int, device: String) -> Bool {
        guard loop == currentLoop - 1, var arrival = arrivals[loop] else { return false }
        arrival.isUndone = true
        arrival.stamp = nextStamp(device)
        arrivals[loop] = arrival
        return true
    }

    /// When the athlete went back out after `loop`. nil if nobody said, or if it's older than a corrected arrival.
    public func wentOut(after loop: Int) -> Date? {
        guard let arrival = arrivals[loop], !arrival.isUndone, let out = departures[loop], !out.isUndone, out.at >= arrival.at else { return nil }
        return out.at
    }

    @discardableResult
    public mutating func athleteIsOut(after loop: Int, at date: Date, device: String) -> Bool {
        guard loop == currentLoop - 1, let arrival = arrivals[loop], date >= arrival.at, wentOut(after: loop) == nil else { return false }
        savedDepartures = departures.merging([loop: Arrival(at: date, isUndone: false, stamp: nextStamp(device))]) { $1 }
        return true
    }

    public mutating func undoDeparture(after loop: Int, device: String) {
        guard loop == currentLoop - 1, var out = departures[loop], !out.isUndone else { return }
        out.isUndone = true
        out.stamp = nextStamp(device)
        savedDepartures?[loop] = out
    }

    /// Only for corrections that RaceBook has checked.
    mutating func setTimes(ofLoop loop: Int, cameIn: Date, wentOut: Date?, device: String) {
        guard let arrival = arrivals[loop], !arrival.isUndone else { return }
        if arrival.at != cameIn { arrivals[loop] = Arrival(at: cameIn, isUndone: false, stamp: nextStamp(device)) }
        if let wentOut, departures[loop]?.at != wentOut || departures[loop]?.isUndone == true {
            savedDepartures = departures.merging([loop: Arrival(at: wentOut, isUndone: false, stamp: nextStamp(device))]) { $1 }
        }
    }

    @discardableResult
    public mutating func addNote(_ text: String, feelings: [Feeling], loop: Int, by person: String, device: String, at date: Date) -> UUID? {
        guard loop >= 1, !text.isEmpty || !feelings.isEmpty else { return nil }
        let note = Note(id: UUID(), loop: loop, at: date, by: person, text: text, feelings: feelings, isDeleted: false, stamp: nextStamp(device))
        savedNotes = allNotes.merging([note.id: note]) { $1 }
        return note.id
    }

    public mutating func deleteNote(_ id: UUID, device: String) {
        guard var note = allNotes[id], !note.isDeleted else { return }
        note.isDeleted = true
        note.stamp = nextStamp(device)
        savedNotes?[id] = note
    }

    /// nil when nobody has answered for this loop.
    public func peed(inLoop loop: Int) -> Bool? { savedBathroom?[loop]?.peed }

    /// nil takes the answer back.
    public mutating func setPeed(_ peed: Bool?, inLoop loop: Int, device: String, at date: Date) {
        guard loop >= 1 else { return }
        savedBathroom = (savedBathroom ?? [:]).merging([loop: BathroomCheck(peed: peed, at: date, stamp: nextStamp(device))]) { $1 }
    }

    // MARK: Syncing

    /// Adds another phone's changes. Nothing logged on either phone is lost. If both changed the same record, the later change is kept.
    public mutating func merge(_ other: RaceLog) {
        entries.merge(other.entries) { $0.stamp >= $1.stamp ? $0 : $1 }
        arrivals.merge(other.arrivals) { $0.stamp >= $1.stamp ? $0 : $1 }
        if savedDepartures != nil || other.savedDepartures != nil {
            savedDepartures = departures.merging(other.departures) { $0.stamp >= $1.stamp ? $0 : $1 }
        }
        if savedBathroom != nil || other.savedBathroom != nil {
            savedBathroom = (savedBathroom ?? [:]).merging(other.savedBathroom ?? [:]) { $0.stamp >= $1.stamp ? $0 : $1 }
        }
        if savedNotes != nil || other.savedNotes != nil { savedNotes = allNotes.merging(other.allNotes) { $0.stamp >= $1.stamp ? $0 : $1 } }
    }

    // MARK: Reading

    /// The loop being run, or about to start. Loop 1 until the first arrival.
    public var currentLoop: Int {
        var loop = 1
        while let arrival = arrivals[loop], !arrival.isUndone { loop += 1 }
        return loop
    }

    public func entries(inLoop loop: Int) -> [Entry] {
        entries.values.filter { $0.loop == loop && !$0.isDeleted }
            .sorted { ($0.loggedAt, $0.id.uuidString) < ($1.loggedAt, $1.id.uuidString) }
    }

    public func notes(inLoop loop: Int) -> [Note] {
        allNotes.values.filter { $0.loop == loop && !$0.isDeleted }.sorted { ($0.at, $0.id.uuidString) < ($1.at, $1.id.uuidString) }
    }

    /// Always added up from the entries, never stored. `missing` lists, for each nutrient, the foods whose label doesn't give it,
    /// so a total is never shown as complete when it isn't.
    /// Carb powder's carbs are left out, because the carb goal is for food. `RaceBook.bottleCarbs` has them.
    public func total(inLoop loop: Int, foods: [UUID: Food]) -> (nutrients: Nutrients, missing: [Nutrient: Set<UUID>]) {
        var sum = Nutrients(), missing: [Nutrient: Set<UUID>] = [:]
        for entry in entries(inLoop: loop) {
            let label = foods[entry.foodID]?.label ?? NutritionLabel()
            sum = sum + (foods[entry.foodID]?.towardGoals ?? Nutrients()) * entry.amount
            for nutrient in label.notListed { missing[nutrient, default: []].insert(entry.foodID) }
        }
        return (sum, missing)
    }

    /// The same food in the same loop from two different people, close together. The app asks; it never removes one by itself.
    public func possibleDuplicates(inLoop loop: Int, within seconds: TimeInterval = 180) -> [PossibleDuplicate] {
        let list = entries(inLoop: loop)
        return list.indices.flatMap { i in
            list[(i + 1)...].filter {
                $0.foodID == list[i].foodID && $0.loggedBy != list[i].loggedBy
                    && $0.loggedAt.timeIntervalSince(list[i].loggedAt) <= seconds
            }.map { PossibleDuplicate(first: list[i], second: $0) }
        }
    }
}
