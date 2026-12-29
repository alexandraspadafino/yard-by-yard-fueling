import SwiftUI
import YardCore


/// One part of the plan, with an Edit button that opens its question.
private struct ReviewCard<Rows: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    var edit: (() -> Void)?
    @ViewBuilder let rows: Rows

    var body: some View {
        Card {
            HStack {
                Text(title).font(.yard(16, bold: true)).accessibilityAddTraits(.isHeader)
                Spacer()
                if let edit {
                    Button("Edit", action: edit).buttonStyle(CardButton()).accessibilityLabel("Edit \(title)")
                }
            }
            .frame(minHeight: 44).padding(.vertical, 4)
            rows
        }
    }
}

private struct ReviewRow: View {
    @Environment(\.theme) private var theme
    let title: String
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.yard(16, bold: true))
            if let detail { Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

/// The whole plan on one page: what still needs a look, then the plan, then how it plays out loop by loop.
struct PlanReview: View {
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    /// The race with this plan. nil while something it needs is missing.
    let book: RaceBook?
    /// True when changing the plan of a race that's already set up.
    let isChange: Bool
    let canEditRace: Bool
    let back: () -> Void
    /// Opens these questions, then returns here.
    let edit: (ClosedRange<Int>) -> Void
    let editProfile: (Int) -> Void
    let done: () -> Void
    @State private var shownLoops = 5

    private struct Issue: Identifiable {
        let id: String
        let detail: String
        let blocks: Bool
        let fix: () -> Void
    }

    private var issues: [Issue] {
        var out: [Issue] = []
        if canEditRace {
            if !draft.isAnswered(1) { out.append(Issue(id: "Race name", detail: "Add a name for the race.", blocks: true) { edit(1...1) }) }
            if !draft.isAnswered(3) || !draft.isAnswered(4) { out.append(Issue(id: "Kind of race", detail: "Something is missing here.", blocks: true) { edit(3...4) }) }
        }
        if !draft.isAnswered(5) { out.append(Issue(id: "Foods", detail: "Add at least one.", blocks: true) { edit(5...5) }) }
        if !draft.isAnswered(6) { out.append(Issue(id: "Goals", detail: "Set carbs and sodium.", blocks: true) { edit(6...6) }) }
        if !draft.isAnswered(7) { out.append(Issue(id: "Caffeine time", detail: "One is before \(draft.section) 2. Pick a later time.", blocks: true) { edit(8...8) }) }
        if draft.isAnswered(7), !draft.isAnswered(8) { out.append(Issue(id: "Schedule", detail: "A food no longer lists the amount you planned.", blocks: true) { edit(8...8) }) }
        let short = draft.foods.filter(\.needsNutrition).map(\.name)
        if !short.isEmpty { out.append(Issue(id: "Foods missing nutrition", detail: short.joined(separator: ", "), blocks: false) { edit(5...5) }) }
        // One row for all of it, and none once the race is on.
        if canEditRace, let skipped = draft.profile?.skipped, let first = skipped.first {
            out.append(Issue(id: "Skipped in your profile", detail: skipped.map(\.title).joined(separator: ", "), blocks: false) { editProfile(first.step) })
        }
        return out
    }

    var body: some View {
        let issues = issues
        SetupPage(title: "Your fueling plan", message: "You start \(draft.section) 1 already fueled. The plan repeats until the race ends.", back: isChange ? nil : back) {
            if !issues.isEmpty {
                ReviewCard(title: issues.contains(where: \.blocks) ? "Fix these first" : "Worth a look") {
                    ForEach(Array(issues.enumerated()), id: \.offset) { n, issue in
                        if n > 0 { RowLine() }
                        PlanRow(title: issue.id, detail: issue.detail, action: issue.fix)
                    }
                }
            }
            ReviewCard(title: "Race", edit: canEditRace ? { edit(1...1) } : nil) {
                ReviewRow(title: draft.name, detail: raceText)
            }
            ReviewCard(title: "Kind of race", edit: canEditRace ? { edit(3...4) } : nil) { ReviewRow(title: kindText, detail: trackingText) }
            ReviewCard(title: "Goals per \(draft.section)", edit: { edit(6...6) }) {
                ReviewRow(title: draft.goal?.text ?? "Not set", detail: "From \(draft.section) 2")
                if let later = draft.laterTarget, draft.isAnswered(6) {
                    RowLine()
                    ReviewRow(title: LoopGoal(carbs: later.goal.carbs, sodium: later.goal.sodium).text, detail: "From \(draft.section) \(later.startingLoop)")
                }
            }
            ReviewCard(title: "On a schedule", edit: { edit(8...8) }) { schedule }
            ReviewCard(title: "Foods", edit: { edit(5...5) }) {
                ReviewRow(title: draft.foods.count == 1 ? "1 food" : "\(draft.foods.count) foods", detail: draft.foods.map(\.name).joined(separator: ", "))
            }
            if let book, draft.goal != nil { loops(book) }
        } footer: {
            Button(isChange ? "Save changes" : "Save my plan", action: done).buttonStyle(MainButton()).disabled(issues.contains(where: \.blocks))
            if isChange { Button("Cancel", action: back).buttonStyle(SecondButton()) }
        }
    }

    @ViewBuilder private var schedule: some View {
        if let bottle = draft.bottle, bottle > 0 { ReviewRow(title: "Bottle", detail: "\(short(FluidUnit.current.shown(bottle))) \(FluidUnit.current.title) of water, every \(draft.section)") }
        else if draft.caffeine.isEmpty, draft.scheduled.isEmpty { ReviewRow(title: "Nothing on a schedule") }
        ForEach(draft.sortedCaffeine) { pick in
            if let food = draft.foods.first(where: { $0.id == pick.foodID }) {
                ReviewRow(title: draft.timeText(pick), detail: "\(food.name), \(servingsText(pick.servings))" + (draft.caffeine(in: pick).map { ", \(short($0)) mg caffeine" } ?? ""))
            }
        }
        ForEach(SupplementKind.scheduleGroups, id: \.self) { group in
            ForEach(draft.scheduled(in: group)) { item in
                if let food = draft.foods.first(where: { $0.id == item.foodID }) { ReviewRow(title: food.name, detail: item.text(food: food, section: draft.section)) }
            }
        }
    }

    private func loops(_ book: RaceBook) -> some View {
        let section = draft.section, first = book.race.actualStart == nil ? 2 : max(2, book.currentLoop(at: .now)), usual = draft.sectionHours.map { $0 * 3600 }
        return ReviewCard(title: "\(section.capitalized) by \(section)") {
            ForEach(first..<first + shownLoops, id: \.self) { loop in
                if loop > first { RowLine() }
                var due = book.planned(inLoop: loop, usualLength: usual).reduce(into: [UUID: Double]()) { $0[$1.foodID, default: 0] += $1.servings ?? 0 }.filter { $0.value > 0 }
                let _ = book.plan.bottle.map { due[Food.water.id] = $0 / FluidUnit.millilitersPerOunce }
                ReviewRow(title: "\(section.capitalized) \(loop): \(book.plan.goal(forLoop: loop)?.text ?? "")", detail: due.isEmpty ? "Food only" : "Food, plus \(book.names(due))")
            }
            if usual == nil, !draft.caffeine.isEmpty || draft.scheduled.contains(where: { if case .everyHours = $0.frequency { true } else { false } }) {
                Text("Add your usual \(section) time under Goals to see caffeine and hourly items here.").font(.yard(13)).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
            }
            Button("Show more \(section)s") { shownLoops += 10 }.buttonStyle(SecondButton()).padding(.vertical, 8)
        }
    }

    private var raceText: String {
        guard let race = draft.race() else { return "" }
        return [race.scheduledStart.raceText(race), race.town?.name].compactMap { $0 }.joined(separator: ". ")
    }

    private var kindText: String {
        func hours(_ h: Double) -> String { "\(short(h)) hours" }
        switch draft.kind {
        case .distance: return raceDistanceName((draft.raceDistance ?? 0) * draft.unit.meters, draft.unit)
        case .fixedTime: return draft.raceHours.map(hours) ?? "Fixed time"
        case .backyard: return "Backyard"
        case nil: return "Not set"
        }
    }

    private var trackingText: String {
        let tracking = switch draft.tracking {
        case .loop: "Tracked by loop"
        case .aidStation: "Tracked by aid station"
        case .time: "Tracked every hour"
        case .noSplit: "Tracked as one total"
        case nil: "Tracking not set"
        }
        return ([tracking] + [draft.targetHours.map { "target \(short($0)) hours" }, draft.cutoffHours.map { "cut-off \(short($0)) hours" }].compactMap { draft.kind == .distance ? $0 : nil }).joined(separator: ", ")
    }
}

extension Date {
    /// Date and time on the race's own clock.
    func raceText(_ race: Race, time: Bool = false) -> String {
        var style = time ? Date.FormatStyle(date: .omitted, time: .shortened) : Date.FormatStyle(date: .complete, time: .shortened)
        style.timeZone = race.timeZone
        return formatted(style)
    }
}
