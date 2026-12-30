import Foundation

public struct Break: Equatable, Sendable {
    public let since: Date
    /// Known only in a backyard race, where the next loop starts on the hour.
    public let until: Date?
    public init(since: Date, until: Date?) { self.since = since; self.until = until }
}

/// One finished loop. A time nobody recorded is nil, never a guess.
public struct LoopTimes: Equatable, Identifiable, Sendable {
    public let loop: Int
    public let began: Date?
    public let cameIn: Date
    public let wentOut: Date?
    public var id: Int { loop }
    public var running: TimeInterval? { began.map { cameIn.timeIntervalSince($0) }.flatMap { $0 >= 0 ? $0 : nil } }
    public var rest: TimeInterval? { wentOut.map { $0.timeIntervalSince(cameIn) } }
}

extension RaceBook {
    /// In a backyard race the clock starts every loop, so nobody has to say when the athlete goes out.
    public var clockStartsLoops: Bool { !race.advancesByClock && race.fixedSection != nil }

    private func clockStart(ofLoop loop: Int) -> Date? {
        clockStartsLoops ? race.fixedSection.map { race.start.addingTimeInterval(Double(loop - 1) * $0) } : nil
    }

    private func wentOut(after loop: Int, at now: Date) -> Date? {
        guard let arrival = log.arrivals[loop], !arrival.isUndone,
              let out = clockStartsLoops ? clockStart(ofLoop: loop + 1) : log.wentOut(after: loop),
              out >= arrival.at, out <= now else { return nil }
        // Nobody goes back out after the finish.
        if let end = race.endedAt, out >= end { return nil }
        return out
    }

    /// The break the athlete is on. nil while they're running, or when nobody taps "Athlete is in".
    public func breakNow(at now: Date) -> Break? {
        let last = log.currentLoop - 1
        guard !race.advancesByClock, !hasEnded, race.actualStart != nil, last >= 1, let arrival = log.arrivals[last] else { return nil }
        if clockStartsLoops {
            // Leaving the tent (tapped) ends the break early, even in a backyard race where the clock starts the next loop.
            guard let next = clockStart(ofLoop: last + 1), next > arrival.at, now < next, log.wentOut(after: last) == nil else { return nil }
            return Break(since: arrival.at, until: next)
        }
        return log.wentOut(after: last) == nil ? Break(since: arrival.at, until: nil) : nil
    }

    private func began(_ loop: Int) -> Date? {
        loop == 1 ? race.actualStart : clockStartsLoops ? clockStart(ofLoop: loop) : log.wentOut(after: loop - 1)
    }

    /// When the loop being run began. nil if nobody said when the athlete went out.
    public var loopBegan: Date? { race.advancesByClock ? nil : began(log.currentLoop) }

    /// When the backyard loop being run closes. nil on a break, because the athlete is already in.
    public func loopCloses(at now: Date) -> Date? {
        guard clockStartsLoops, !hasEnded, race.actualStart != nil, breakNow(at: now) == nil else { return nil }
        return clockStart(ofLoop: log.currentLoop + 1)
    }

    /// Ten minutes before the current backyard loop closes. Worked out ahead, so the phone can buzz while the app is closed.
    public func closingAlert(after now: Date) -> Date? {
        guard clockStartsLoops, !hasEnded, race.actualStart != nil, let closes = clockStart(ofLoop: log.currentLoop + 1) else { return nil }
        let at = closes.addingTimeInterval(-600)
        return at > now ? at : nil
    }

    /// Every finished loop, in order.
    public func loopTimes(at now: Date) -> [LoopTimes] {
        guard !race.advancesByClock else { return [] }
        return (1..<log.currentLoop).compactMap { loop in
            log.arrivals[loop].map { LoopTimes(loop: loop, began: began(loop), cameIn: $0.at, wentOut: wentOut(after: loop, at: now)) }
        }
    }

    /// Refuses times that are in the future or out of order with the loops around them.
    @discardableResult
    public mutating func fixTimes(ofLoop loop: Int, cameIn: Date, wentOut: Date?, device: String, now: Date) -> Bool {
        guard loop >= 1, loop < log.currentLoop, let start = race.actualStart else { return false }
        let before = loop == 1 ? start : log.wentOut(after: loop - 1) ?? log.arrivals[loop - 1]?.at ?? start
        let after = (loop + 1 < log.currentLoop ? log.arrivals[loop + 1]?.at : nil) ?? race.endedAt ?? now
        let out = clockStartsLoops ? nil : wentOut
        guard cameIn > before, cameIn <= after, cameIn <= now, out.map({ $0 >= cameIn && $0 <= after && $0 <= now }) ?? true else { return false }
        log.setTimes(ofLoop: loop, cameIn: cameIn, wentOut: out, device: device)
        return true
    }
}
