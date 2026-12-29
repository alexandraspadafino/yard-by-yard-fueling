import Foundation

/// A caffeine time as the athlete picks it: a clock time on a day of the race, in the race's own time zone.
/// Kept this way so it still means the same thing if the race's date or town changes during setup.
public struct CaffeinePick: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    /// 0 is race day.
    public var day: Int
    public var hour, minute: Int
    public var foodID: UUID
    public var servings: Double
    public init(id: UUID = UUID(), day: Int, hour: Int, minute: Int, foodID: UUID, servings: Double) {
        self.id = id; self.day = day; self.hour = hour; self.minute = minute; self.foodID = foodID; self.servings = servings
    }
}

/// Loop numbers as people type them, such as "2, 5, 10-14".
public enum LoopList {
    /// nil if any part isn't a loop number from 2 to 999.
    public static func parse(_ text: String) -> Set<Int>? {
        var loops = Set<Int>()
        for part in text.replacingOccurrences(of: "–", with: "-").split(whereSeparator: { $0 == "," || $0 == ";" || $0 == "." }) {
            let part = part.trimmingCharacters(in: .whitespaces)
            if part.isEmpty { continue }
            // Without commas, "2 5 9" is a list too.
            let ends = part.split(separator: "-", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            if ends.count == 1 {
                for word in part.split(separator: " ") {
                    guard let n = Int(word), (2...999).contains(n) else { return nil }
                    loops.insert(n)
                }
            } else {
                guard ends.count == 2, let a = Int(ends[0]), let b = Int(ends[1]), a >= 2, b <= 999, a <= b else { return nil }
                loops.formUnion(a...b)
            }
        }
        return loops.isEmpty ? nil : loops
    }

    public static func text(_ loops: Set<Int>) -> String {
        var runs: [ClosedRange<Int>] = []
        for n in loops.sorted() {
            if let last = runs.last, last.upperBound == n - 1 { runs[runs.count - 1] = last.lowerBound...n } else { runs.append(n...n) }
        }
        return runs.map { $0.count == 1 ? "\($0.lowerBound)" : $0.count == 2 ? "\($0.lowerBound), \($0.upperBound)" : "\($0.lowerBound)-\($0.upperBound)" }.joined(separator: ", ")
    }
}

extension RaceDraft {
    public var section: String { tracking?.section ?? "loop" }
    /// Only caffeine supplements are planned. A drink like cola still counts toward caffeine when it's logged, but it isn't scheduled.
    public var caffeineFoods: [Food] { foods.filter { $0.hasCaffeineDose || (!$0.canSuggest && ($0.label[.caffeine] ?? 0) > 0) } }

    public func timeZone(phone: TimeZone = .current) -> TimeZone { foundTown?.timeZone.flatMap(TimeZone.init(identifier:)) ?? phone }

    private func calendar(_ phone: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone(phone: phone)
        return c
    }

    public func startDate(phone: TimeZone = .current) -> Date? { calendar(phone).date(from: start) }

    public func date(of pick: CaffeinePick, phone: TimeZone = .current) -> Date? {
        let c = calendar(phone)
        guard let raceDay = c.date(from: DateComponents(year: start.year, month: start.month, day: start.day)),
              let day = c.date(byAdding: .day, value: pick.day, to: raceDay) else { return nil }
        return c.date(bySettingHour: pick.hour, minute: pick.minute, second: 0, of: day)
    }

    /// Nothing is planned for loop 1. When loops have no fixed length, only the start itself can be checked.
    private func earliestCaffeine(_ phone: TimeZone) -> Date? {
        startDate(phone: phone)?.addingTimeInterval(race(phoneTimeZone: phone)?.fixedSection ?? 0)
    }

    public func isTooEarly(_ pick: CaffeinePick, phone: TimeZone = .current) -> Bool {
        guard let date = date(of: pick, phone: phone), let earliest = earliestCaffeine(phone) else { return true }
        return date < earliest
    }

    /// Where the time picker begins: the first moment caffeine could be planned.
    public func firstCaffeinePick(phone: TimeZone = .current) -> CaffeinePick {
        let c = calendar(phone)
        let at = earliestCaffeine(phone) ?? .now, raceDay = startDate(phone: phone) ?? at
        let day = c.dateComponents([.day], from: c.startOfDay(for: raceDay), to: c.startOfDay(for: at)).day ?? 0
        return CaffeinePick(day: day, hour: c.component(.hour, from: at), minute: c.component(.minute, from: at), foodID: UUID(), servings: 1)
    }

    public var sortedCaffeine: [CaffeinePick] { caffeine.sorted { ($0.day, $0.hour, $0.minute, $0.id.uuidString) < ($1.day, $1.hour, $1.minute, $1.id.uuidString) } }

    /// Also takes the food out of the schedule and caffeine times.
    public mutating func removeFood(_ id: UUID) {
        foods.removeAll { $0.id == id }
        scheduled.removeAll { $0.foodID == id }
        caffeine.removeAll { $0.foodID == id }
    }

    /// The later goals change carbs and sodium, so the fluid goal carries on.
    private func withFluids(_ target: LoopTarget) -> LoopTarget {
        var target = target
        target.goal.fluids = target.goal.fluids ?? fluidGoal
        return target
    }

    public func plan(phone: TimeZone = .current) -> FuelingPlan {
        FuelingPlan(targets: goal.map { [LoopTarget(goal: $0)] + (laterTarget.map { [withFluids($0)] } ?? []) + (raceGoalChanges ?? []) } ?? [], scheduled: scheduled,
                    caffeine: sortedCaffeine.compactMap { p in date(of: p, phone: phone).map { CaffeineTime(id: p.id, at: $0, foodID: p.foodID, servings: p.servings) } }, bottle: bottle.flatMap { $0 > 0 ? $0 : nil })
    }

    public func book(phone: TimeZone = .current) -> RaceBook? {
        race(phoneTimeZone: phone).map { RaceBook(race: $0, foods: foods, plan: plan(phone: phone)) }
    }
}
