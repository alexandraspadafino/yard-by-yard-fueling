import SwiftUI
import YardCore

/// Which plan page is open over the questions. A new one comes with the food it's for.
enum PlanPage {
    case caffeine(CaffeinePick?, food: UUID)
    case schedule(ScheduledItem?, food: UUID)
}

private let raceClock: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .gmt
    return c
}()

func short(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0...2))) }
func servingsText(_ n: Double) -> String { n == 1 ? "1 serving" : "\(short(n)) servings" }

extension ScheduledItem {
    func text(food: Food, section: String) -> String {
        let much: String
        switch amount {
        case .servings(let n): much = servingsText(n)
        case .nutrient(let nutrient, let n):
            let each = amount.servings(of: food).map { " (\(servingsText($0)))" } ?? ""
            much = "\(short(n)) \(nutrient.unit.isEmpty ? "" : nutrient.unit + " ")\(nutrient.rawValue)\(each)"
        }
        let often = switch frequency {
        case .everyLoops(let n, let first): "every \(n == 1 ? section : "\(n) \(section)s"), from \(section) \(first)"
        case .everyHours(let n, let first): "every \(n == 1 ? "hour" : "\(short(n)) hours"), from hour \(short(first))"
        case .onlyLoops(let loops): "only on \(section)\(loops.count == 1 ? "" : "s") \(LoopList.text(loops))"
        }
        return "\(much) \(often). \(place == .carried ? "Carried." : "At the stop.")"
    }
}

extension RaceDraft {
    func timeText(_ pick: CaffeinePick) -> String {
        guard let date = date(of: pick) else { return "" }
        var style = Date.FormatStyle(date: .omitted, time: .shortened).weekday(.wide)
        style.timeZone = timeZone()
        return date.formatted(style)
    }
}

/// A row that opens its item for editing.
struct PlanRow: View {
    @Environment(\.theme) private var theme
    let title: String
    let detail: String
    var problem: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.yard(16, bold: true))
                    Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    if let problem { Text(problem).font(.yard(13, bold: true)).foregroundStyle(Color(theme.cardHighlight)) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).accessibilityHidden(true)
            }
            .padding(.vertical, 11).contentShape(.rect)
        }
        .buttonStyle(StillButton())
        .accessibilityHint("Opens it for editing")
    }
}

struct RowLine: View {
    @Environment(\.theme) private var theme
    var body: some View { Rectangle().fill(Color(theme.line)).frame(height: 1) }
}

extension Food {
    /// The part of the schedule this shows under. A food with caffeine goes under caffeine. Gels and regular foods share the last one.
    var scheduleGroup: SupplementKind { hasCaffeineDose ? .caffeine : canSuggest || kind == .gel ? .other : kind }
}
extension SupplementKind {
    static let scheduleGroups: [SupplementKind] = [.caffeine, .electrolytes, .carbPowder, .other]
    var scheduleTitle: String { self == .other ? "Other supplements, such as gels" : title }
}
extension RaceDraft {
    func scheduled(in group: SupplementKind) -> [ScheduledItem] { scheduled.filter { item in foods.first { $0.id == item.foodID }?.scheduleGroup == group } }
}

/// What's planned next to the published ranges. It never blocks anything.
struct CaffeineNote: View {
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    /// The dose being edited, in milligrams.
    var dose: Double?

    var body: some View {
        let kg = draft.profile?.weightKg
        // Without a weight, the amount given for an average adult.
        let atOnce = kg.map(TypicalRange.caffeineAtOnce) ?? 200, daily = TypicalRange.caffeinePerDay
        let biggest = dose ?? draft.caffeine.compactMap(draft.caffeine(in:)).max() ?? 0, day = draft.mostCaffeineInADay()
        if biggest > 0 || day > 0 {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(dose == nil ? "Largest dose: \(short(biggest)) mg" : "This dose: \(short(biggest)) mg").font(.yard(16, bold: true))
                    Text("Most in 24 hours: \(short(day)) mg").font(.yard(16, bold: true))
                    if biggest > atOnce { Text("That dose is above the typical range below.").font(.yard(13)) }
                    if day > daily { Text("The 24-hour total is above the typical range below.").font(.yard(13)) }
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
            }
        }
        RangeNote(lines: ["Up to about \(short(atOnce)) mg at once\(kg == nil ? "" : " for your weight").", "Up to \(short(daily)) mg in 24 hours, for healthy adults who aren't pregnant."]
                  + (draft.profile?.shouldAskDoctorAboutCaffeine == true ? ["Check with your doctor about caffeine."] : []), source: TypicalRange.caffeineSource)
    }
}

/// Everything added on the foods page that can be taken at set times, each with its schedule. Nothing is added here.
struct ScheduleQuestion: View {
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    let open: (PlanPage) -> Void
    let goToFoods: () -> Void

    private func isScheduled(_ food: Food) -> Bool { draft.scheduled.contains { $0.foodID == food.id } || draft.caffeine.contains { $0.foodID == food.id } }

    var body: some View {
        let all = draft.foods.filter { !$0.canSuggest || $0.hasCaffeineDose || isScheduled($0) }
        ForEach(SupplementKind.scheduleGroups, id: \.self) { group in
            let foods = all.filter { $0.scheduleGroup == group }
            if !foods.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.scheduleTitle).font(.yard(16, bold: true)).padding(.top, 6).accessibilityAddTraits(.isHeader)
                    Card {
                        ForEach(foods) { food in
                            if food.id != foods.first?.id { RowLine() }
                            row(food)
                        }
                    }
                    if group == .caffeine { CaffeineNote(draft: draft) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        if all.isEmpty {
            Card {
                Text("You haven't added any supplements, so there's nothing to schedule.").font(.yard(16)).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
            }
        }
        Button("Add more on the foods page", action: goToFoods).buttonStyle(SecondButton())
    }

    @ViewBuilder private func row(_ food: Food) -> some View {
        let isCaffeine = draft.caffeineFoods.contains { $0.id == food.id }
        let picks = draft.sortedCaffeine.filter { $0.foodID == food.id }, items = draft.scheduled.filter { $0.foodID == food.id }
        let hasAny = !picks.isEmpty || !items.isEmpty
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(food.name).font(.yard(16, bold: true))
                Text(food.needsCaffeine ? "Caffeine not listed. Add it on the foods page, so it can be scheduled." : hasAny ? food.serving.flatMap { $0.isEmpty ? nil : $0 } ?? "1 serving" : "Not on a schedule").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
            if food.needsCaffeine {
                Button("Fix", action: goToFoods).buttonStyle(CardButton()).accessibilityLabel("Add the caffeine for \(food.name)")
            } else {
            Button(isCaffeine ? "Add a time" : hasAny ? "Add another" : "Schedule") { open(isCaffeine ? .caffeine(nil, food: food.id) : .schedule(nil, food: food.id)) }
                .buttonStyle(CardButton()).accessibilityLabel(isCaffeine ? "Add a time for \(food.name)" : "Schedule \(food.name)")
            }
        }
        .padding(.vertical, 10)
        ForEach(picks) { pick in
            let mg = food.label[.caffeine].map { ", \(short($0 * pick.servings)) mg caffeine" } ?? ", caffeine not listed"
            PlanRow(title: draft.timeText(pick), detail: "\(servingsText(pick.servings))\(mg)",
                    problem: draft.isTooEarly(pick) ? "This is before \(draft.section) 2. Pick a later time." : nil) { open(.caffeine(pick, food: food.id)) }
        }
        ForEach(items) { item in
            PlanRow(title: "On a schedule", detail: item.text(food: food, section: draft.section),
                    problem: item.amount.servings(of: food) == nil ? "The food no longer lists this amount. Tap to fix it." : nil) { open(.schedule(item, food: food.id)) }
        }
    }
}

struct CaffeinePage: View {
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    let isNew: Bool
    let back: () -> Void
    let save: (CaffeinePick) -> Void
    let delete: () -> Void
    @State private var pick: CaffeinePick
    @State private var servings: Double?
    private let foodID: UUID

    init(draft: RaceDraft, pick: CaffeinePick?, food: UUID, back: @escaping () -> Void, save: @escaping (CaffeinePick) -> Void, delete: @escaping () -> Void) {
        self.draft = draft; self.back = back; self.save = save; self.delete = delete
        isNew = pick == nil
        _pick = State(initialValue: pick ?? draft.firstCaffeinePick())
        foodID = food
        _servings = State(initialValue: pick?.servings ?? 1)
    }

    private var time: Binding<Date> {
        Binding { raceClock.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: pick.hour, minute: pick.minute)) ?? .now } set: {
            pick.hour = raceClock.component(.hour, from: $0)
            pick.minute = raceClock.component(.minute, from: $0)
            // 2 AM in a race that starts at 7 AM means the next morning.
            if draft.isTooEarly(pick) { pick.day += 1 }
        }
    }

    private var isValid: Bool { !draft.isTooEarly(pick) && (servings.map { $0 > 0 && $0 <= 20 } ?? false) }

    /// The plan as it would be with this dose saved.
    private func trial(_ foodID: UUID, _ servings: Double) -> (draft: RaceDraft, dose: Double) {
        var pick = pick, trial = draft
        pick.foodID = foodID; pick.servings = servings
        trial.caffeine = trial.caffeine.filter { $0.id != pick.id } + [pick]
        return (trial, trial.caffeine(in: pick) ?? 0)
    }

    private func dayName(_ day: Int) -> String {
        var p = pick
        p.day = day
        guard let date = draft.date(of: p) else { return "Day \(day + 1)" }
        var style = Date.FormatStyle.dateTime.weekday(.wide).month(.abbreviated).day()
        style.timeZone = draft.timeZone()
        return date.formatted(style)
    }

    var body: some View {
        SetupPage(title: draft.foods.first { $0.id == foodID }?.name ?? "Caffeine", message: "When do you want to take it?", back: back) {
            Field(label: "What time?") { DatePicker("What time?", selection: time, displayedComponents: .hourAndMinute).labelsHidden() }
                .environment(\.timeZone, .gmt).environment(\.calendar, raceClock)
            Field(label: "What day?") {
                Picker("What day?", selection: $pick.day) {
                    ForEach(0...max(draft.lastDay(), pick.day), id: \.self) { Text(dayName($0)).tag($0) }
                }
                .labelsHidden().pickerStyle(.menu)
            }
            if draft.isTooEarly(pick) { Text("Nothing is planned before \(draft.section) 2. Pick a later time or day.").font(.yard(13, bold: true)) }
            StepField(label: "How many servings", step: 1, least: 1, value: $servings)
            if let servings, servings > 0 {
                let trial = trial(foodID, servings)
                CaffeineNote(draft: trial.draft, dose: trial.dose)
            }
            if !isNew { Button("Delete this time", action: delete).buttonStyle(SecondButton()) }
        } footer: {
            Button("Save") {
                guard let servings else { return }
                pick.foodID = foodID; pick.servings = servings
                save(pick)
            }
            .buttonStyle(MainButton()).disabled(!isValid)
        }
    }
}

struct SchedulePage: View {
    private enum Often: Hashable { case loops, hours, only }
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    let original: ScheduledItem?
    let back: () -> Void
    let save: (ScheduledItem) -> Void
    let delete: () -> Void
    private let foodID: UUID
    @State private var byServing = true
    @State private var nutrient = Nutrient.sodium
    @State private var amount: Double? = 1
    @State private var often = Often.loops
    @State private var every: Double? = 1
    @State private var first: Double? = 2
    @State private var only = ""
    @State private var place = ScheduledItem.Place.atStop

    init(draft: RaceDraft, item: ScheduledItem?, food: UUID, back: @escaping () -> Void, save: @escaping (ScheduledItem) -> Void,
         delete: @escaping () -> Void) {
        self.draft = draft; original = item; foodID = food; self.back = back; self.save = save; self.delete = delete
        guard let item else { return }
        _place = State(initialValue: item.place)
        switch item.amount {
        case .servings(let n): _amount = State(initialValue: n)
        case .nutrient(let which, let n):
            _byServing = State(initialValue: false); _nutrient = State(initialValue: which); _amount = State(initialValue: n)
        }
        switch item.frequency {
        case .everyLoops(let n, let start): _every = State(initialValue: Double(n)); _first = State(initialValue: Double(start))
        case .everyHours(let n, let start): _often = State(initialValue: .hours); _every = State(initialValue: n); _first = State(initialValue: start)
        case .onlyLoops(let loops): _often = State(initialValue: .only); _only = State(initialValue: LoopList.text(loops))
        }
    }

    private var section: String { draft.section }
    private var food: Food? { draft.foods.first { $0.id == foodID } }
    private var nutrients: [Nutrient] { Nutrient.formOrder.filter { (food?.label[$0] ?? 0) > 0 } }

    private var chosenAmount: Amount? {
        guard let amount, amount > 0, let food else { return nil }
        let a: Amount = byServing ? .servings(amount) : .nutrient(nutrient, amount)
        return a.servings(of: food).map { $0 <= 50 } == true ? a : nil
    }

    private var frequency: Frequency? {
        if often == .only { return LoopList.parse(only).map { .onlyLoops($0) } }
        guard let every, let first, first >= 2, first <= 999, every <= 999 else { return nil }
        if often == .hours { return every >= 0.25 ? .everyHours(every, startingHour: first) : nil }
        return every >= 1 && every == every.rounded() && first == first.rounded() ? .everyLoops(Int(every), startingLoop: Int(first)) : nil
    }

    private var item: ScheduledItem? {
        guard let food, let chosenAmount, let frequency else { return nil }
        return ScheduledItem(id: original?.id ?? UUID(), foodID: food.id, amount: chosenAmount, frequency: frequency, place: place)
    }

    var body: some View {
        SetupPage(title: food?.name ?? "Schedule", message: "How do you want to take it?", back: back) {
            if food != nil {
                heading("How much each time")
                if !nutrients.isEmpty {
                    Segments(options: [("By serving", true), ("By amount", false)], selection: $byServing)
                }
                if byServing || nutrients.isEmpty {
                    StepField(label: food?.serving.flatMap { $0.isEmpty ? nil : "Servings (1 is \($0))" } ?? "Servings", step: 1, value: $amount)
                } else {
                    Field(label: "Of what") {
                        Picker("Of what", selection: $nutrient) { ForEach(nutrients, id: \.self) { Text($0.title).tag($0) } }.labelsHidden().pickerStyle(.menu)
                    }
                    StepField(label: nutrient.unit.isEmpty ? nutrient.title : "\(nutrient.title), \(nutrient.unit)", step: nutrient == .carbs ? 5 : 50, value: $amount)
                    if let food, let n = chosenAmount?.servings(of: food) { muted("That's \(servingsText(n)).") }
                }
                heading("How often")
                Segments(options: section == "hour" ? [("Every few hours", .loops), ("Certain hours", .only)]
                         : [("By \(section)", .loops), ("By hour", .hours), ("Certain \(section)s", .only)], selection: $often)
                if often == .only {
                    Field(label: "Which \(section)s") {
                        TextField("Which \(section)s", text: $only, prompt: Text("2, 5, 10-14").foregroundStyle(Color(theme.cardMutedInk)))
                            .keyboardType(.numbersAndPunctuation).submitLabel(.done).accessibilityLabel("Which \(section)s")
                    }
                    if !only.isEmpty, frequency == nil { warning("Use numbers from 2 up, such as 2, 5, 10-14.") }
                } else {
                    let unit = often == .hours ? "hour" : section
                    StepField(label: "Every how many \(unit)s", step: 1, least: 1, value: $every)
                    StepField(label: "Starting with \(unit)", step: 1, least: 2, value: $first)
                    if let first, first < 2 { warning("Nothing is planned for \(unit) 1. Start with \(unit) 2 or later.") }
                }
                heading("Where")
                Segments(options: [("At the stop", .atStop), ("Carried", .carried)], selection: $place)
                if let item, let food { Text(item.text(food: food, section: section)).font(.yard(16, bold: true)).padding(.top, 4) }
            }
            if original != nil { Button("Delete from schedule", action: delete).buttonStyle(SecondButton()) }
        } footer: {
            Button("Save") { if let item { save(item) } }.buttonStyle(MainButton()).disabled(item == nil)
        }
        .onAppear { if !nutrients.contains(nutrient) { nutrient = nutrients.first ?? .sodium } }
        .onChange(of: byServing) { amount = byServing ? 1 : nil }
        .onChange(of: nutrient) { if !byServing { amount = nil } }
    }

    private func heading(_ text: String) -> some View { Text(text).font(.yard(16, bold: true)).padding(.top, 4) }
    private func muted(_ text: String) -> some View { Text(text).font(.yard(13)).foregroundStyle(Color(theme.mutedInk)) }
    private func warning(_ text: String) -> some View { Text(text).font(.yard(13, bold: true)) }
}
