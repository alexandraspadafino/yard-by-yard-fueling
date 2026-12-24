import Foundation

public struct Reminder: Equatable, Sendable {
    public let at: Date
    /// How long nothing will have been logged by then.
    public let quiet: TimeInterval
    public init(at: Date, quiet: TimeInterval) { self.at = at; self.quiet = quiet }
}

extension RaceBook {
    /// The next times to remind, worked out ahead so the phone can alert with no signal and the app closed.
    /// Nothing is planned for loop 1, so the clock starts when loop 2 does. Every log starts it again.
    public func reminders(after now: Date, limit: Int = 24) -> [Reminder] {
        guard let every = race.reminderAfter, every > 0, let start = race.actualStart, !hasEnded else { return [] }
        let begins: Date
        if race.advancesByClock {
            guard let length = race.fixedSection else { return [] }
            begins = start.addingTimeInterval(length)
        } else {
            guard log.currentLoop > 1, let first = log.arrivals[1] else { return [] }
            begins = first.at
        }
        let last = log.entries.values.filter { !$0.isDeleted }.map(\.loggedAt).max()
        let from = max(begins, last ?? begins)
        let next = max(1, Int((now.timeIntervalSince(from) / every).rounded(.down)) + 1)
        return (next..<next + limit).map { Reminder(at: from.addingTimeInterval(Double($0) * every), quiet: Double($0) * every) }
    }
}
