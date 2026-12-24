import SwiftUI
import YardCore

private func short(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0...2))) }

/// One part of the plan, with an Edit button that opens it right on the page.
private struct ReviewCard<Rows: View, Editor: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    let isEditing: Bool
    let toggle: () -> Void
    @ViewBuilder let rows: Rows
    @ViewBuilder let editor: Editor

    var body: some View {
        Card {
            HStack {
                Text(title).font(.yard(16, bold: true)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: toggle) {
                    Text(isEditing ? "Done" : "Edit").font(.yard(14, bold: true)).padding(.horizontal, 16).frame(minHeight: 44)
                        .background(Color(theme.card.mixed(with: theme.farHill, 0.32)), in: .capsule)
                }
                .buttonStyle(StillButton())
                .accessibilityLabel(isEditing ? "Done editing \(title)" : "Edit \(title)")
            }
            .padding(.vertical, 4)
            if isEditing { VStack(spacing: 10) { editor }.padding(.bottom, 10) } else { rows }
        }
    }
}

private struct ReviewRow: View {
    @Environment(\.theme) private var theme
    let title: String
    var detail: String?
    var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.yard(14.5, bold: true))
            if let detail { Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }
            if let problem { Text(problem).font(.yard(13, bold: true)).foregroundStyle(Color(theme.accent)) }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}

/// Changes an amount without leaving the page.
private struct AmountStepper: View {
    @Environment(\.theme) private var theme
    let name: String
    let value: String
    let change: (Double) -> Void

    var body: some View {
        HStack(spacing: 8) {
            nudge("minus", "Less", -1)
            Text(value).font(.yard(14.5, bold: true)).frame(maxWidth: .infinity)
            nudge("plus", "More", 1)
        }
    }

    private func nudge(_ icon: String, _ word: String, _ by: Double) -> some View {
        Button { change(by) } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).frame(width: 50, height: 46)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(theme.cardMutedInk), lineWidth: 1.5))
        }
        .buttonStyle(StillButton())
        .accessibilityLabel("\(word): \(name)")
    }
}

/// The whole plan on one page. Every part can be changed here before "Looks right".
struct PlanReview: View {
    enum Part { case goals, schedule, caffeine }
    @Environment(\.theme) private var theme
    @Binding var draft: RaceDraft
    @Binding var editing: Part?
    /// True when changing the plan of a race that's already set up.
    let isChange: Bool
    let canEditRace: Bool
    let back: () -> Void
    let open: (PlanPage) -> Void
    let editRace: () -> Void
    let editFoods: () -> Void
    let done: () -> Void

    private var isReady: Bool { [6, 7, 9].allSatisfy(draft.isAnswered) }

    var body: some View {
        SetupPage(title: "Your fueling plan", message: "Nothing on \(draft.section) 1. The plan repeats until the race ends.", back: isChange ? nil : back) {
            goals
            schedule
            caffeine
            Card {
                link("Foods", draft.foods.count == 1 ? "1 food" : "\(draft.foods.count) foods", "Edit Foods", editFoods)
                if canEditRace {
                    RowLine()
                    link(draft.name, raceText, "Edit race details", editRace)
                }
            }
            if !isReady { Text("Something above needs fixing before you go on.").font(.yard(13.5, bold: true)) }
        } footer: {
            Button(isChange ? "Save changes" : "Looks right", action: done).buttonStyle(MainButton()).disabled(!isReady)
            if isChange { Button("Cancel", action: back).buttonStyle(OutlineButton()) }
        }
    }

    private func toggle(_ part: Part) { editing = editing == part ? nil : part }

    private func link(_ title: String, _ detail: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        PlanRow(title: title, detail: detail, action: action).accessibilityIdentifier(label)
    }

    private var goals: some View {
        ReviewCard(title: "Goals per \(draft.section)", isEditing: editing == .goals, toggle: { toggle(.goals) }) {
            ReviewRow(title: draft.goal?.text ?? "Not set", detail: "Every \(draft.section), from \(draft.section) 2",
                      problem: draft.goal == nil ? "Tap Edit and enter both numbers." : nil)
            if let later = draft.laterTarget {
                RowLine()
                ReviewRow(title: later.goal.text, detail: "From \(draft.section) \(later.startingLoop)")
            }
        } editor: {
            StepField(label: "Carbs, g", step: 5, value: $draft.carbGoal)
            StepField(label: "Sodium, mg", step: 50, value: $draft.sodiumGoal)
            Button(draft.laterTarget.map { "From \(draft.section) \($0.startingLoop): \($0.goal.text)" } ?? "Change it from a later \(draft.section)") { open(.laterGoals) }
                .buttonStyle(OutlineButton())
        }
    }

    private var schedule: some View {
        ReviewCard(title: "On a schedule", isEditing: editing == .schedule, toggle: { toggle(.schedule) }) {
            if draft.scheduled.isEmpty { ReviewRow(title: "Nothing scheduled") }
            ForEach(draft.scheduled) { item in
                if item.id != draft.scheduled.first?.id { RowLine() }
                if let food = food(item.foodID) {
                    ReviewRow(title: food.name, detail: item.text(food: food, section: draft.section), problem: problem(item, food))
                }
            }
        } editor: {
            ForEach($draft.scheduled) { $item in
                if let food = food(item.foodID) {
                    PlanRow(title: food.name, detail: item.text(food: food, section: draft.section), problem: problem(item, food)) { open(.schedule(item)) }
                    AmountStepper(name: food.name, value: amountText(item.amount)) { item.amount = item.amount.nudged($0) }
                    RowLine()
                }
            }
            Button("Add an item") { open(.schedule(nil)) }.buttonStyle(OutlineButton())
        }
    }

    private var caffeine: some View {
        ReviewCard(title: "Caffeine", isEditing: editing == .caffeine, toggle: { toggle(.caffeine) }) {
            if draft.caffeine.isEmpty { ReviewRow(title: "No caffeine planned") }
            let picks = draft.sortedCaffeine
            ForEach(picks) { pick in
                if pick.id != picks.first?.id { RowLine() }
                ReviewRow(title: draft.timeText(pick), detail: detail(pick), problem: problem(pick))
            }
        } editor: {
            ForEach(draft.sortedCaffeine) { pick in
                PlanRow(title: draft.timeText(pick), detail: detail(pick), problem: problem(pick)) { open(.caffeine(pick)) }
                AmountStepper(name: draft.timeText(pick), value: servingsText(pick.servings)) { by in
                    guard let i = draft.caffeine.firstIndex(where: { $0.id == pick.id }),
                          case .servings(let n) = Amount.servings(pick.servings).nudged(by) else { return }
                    draft.caffeine[i].servings = n
                }
                RowLine()
            }
            if draft.caffeineFoods.isEmpty {
                Text("None of your foods list caffeine. Add one under Foods first.").font(.yard(13.5))
            } else {
                Button("Add a time") { open(.caffeine(nil)) }.buttonStyle(OutlineButton())
            }
        }
    }

    private func food(_ id: UUID) -> Food? { draft.foods.first { $0.id == id } }
    private func problem(_ item: ScheduledItem, _ food: Food) -> String? {
        item.amount.servings(of: food) == nil ? "The food no longer lists this amount. Tap Edit to fix it." : nil
    }
    private func problem(_ pick: CaffeinePick) -> String? {
        draft.isTooEarly(pick) ? "This is before \(draft.section) 2. Pick a later time." : nil
    }
    private func detail(_ pick: CaffeinePick) -> String {
        guard let food = food(pick.foodID) else { return "" }
        return "\(food.name), \(servingsText(pick.servings))" + (food.label[.caffeine].map { ", \(short($0 * pick.servings)) mg caffeine" } ?? ", caffeine not listed")
    }
    private func amountText(_ amount: Amount) -> String {
        switch amount {
        case .servings(let n): servingsText(n)
        case .nutrient(let nutrient, let n): "\(short(n)) \(nutrient.unit) \(nutrient.rawValue)"
        }
    }

    private var raceText: String {
        guard let race = draft.race() else { return "" }
        let kind: String
        switch race.format {
        case .distance(let meters): kind = "\(short(meters / race.unit.meters)) \(race.unit == .miles ? "miles" : "km")"
        case .fixedTime: kind = "Fixed time"
        case .backyard: kind = "Backyard"
        }
        return [race.scheduledStart.raceText(race), race.town?.name, kind].compactMap { $0 }.joined(separator: ". ")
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
