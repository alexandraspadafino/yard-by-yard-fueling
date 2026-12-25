import SwiftUI
import YardCore

/// Which plan page is open over the questions.
enum PlanPage {
    case caffeine(CaffeinePick?)
    /// kind limits the foods to one category, such as carb powder. nil lists them all.
    case schedule(ScheduledItem?, kind: SupplementKind? = nil)
}

private let raceClock: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .gmt
    return c
}()

private func short(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0...2))) }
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
                    Text(title).font(.yard(14.5, bold: true))
                    Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    if let problem { Text(problem).font(.yard(13, bold: true)).foregroundStyle(Color(theme.accent)) }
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

struct CaffeineRows: View {
    let draft: RaceDraft
    let open: (PlanPage) -> Void

    var body: some View {
        Card {
            let picks = draft.sortedCaffeine
            ForEach(picks) { pick in
                if pick.id != picks.first?.id { RowLine() }
                if let food = draft.foods.first(where: { $0.id == pick.foodID }) {
                    let mg = food.label[.caffeine].map { ", \(short($0 * pick.servings)) mg caffeine" } ?? ", caffeine not listed"
                    PlanRow(title: draft.timeText(pick), detail: "\(food.name), \(servingsText(pick.servings))\(mg)",
                            problem: draft.isTooEarly(pick) ? "This is before \(draft.section) 2. Pick a later time." : nil) { open(.caffeine(pick)) }
                }
            }
        }
    }
}

struct CaffeineQuestion: View {
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    let open: (PlanPage) -> Void
    let addFood: () -> Void

    var body: some View {
        if !draft.caffeine.isEmpty { CaffeineRows(draft: draft, open: open) }
        if draft.caffeineFoods.isEmpty {
            Text("No caffeine sources yet. Add one, or tap No caffeine to go on.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            Button("Add caffeine source", action: addFood).buttonStyle(OutlineButton())
        } else {
            Button("Add a time") { open(.caffeine(nil)) }.buttonStyle(OutlineButton())
        }
    }
}

struct ScheduleQuestion: View {
    @Environment(\.theme) private var theme
    let draft: RaceDraft
    let open: (PlanPage) -> Void

    private func items(_ kind: SupplementKind) -> [ScheduledItem] {
        draft.scheduled.filter { item in draft.foods.first { $0.id == item.foodID }?.kind == kind }
    }

    var body: some View {
        Text("Caffeine").font(.yard(16, bold: true)).padding(.top, 4)
        if draft.caffeine.isEmpty {
            Text("No caffeine planned.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
        } else { CaffeineRows(draft: draft, open: open) }
        if !draft.caffeineFoods.isEmpty { Button("Add caffeine") { open(.caffeine(nil)) }.buttonStyle(OutlineButton()) }
        group(.carbPowder)
        group(.electrolytes)
    }

    /// One category's scheduled items, and a button that schedules another from that category only.
    private func group(_ kind: SupplementKind) -> some View {
        let rows = items(kind)
        return VStack(alignment: .leading, spacing: 8) {
            Text(kind.title).font(.yard(16, bold: true)).padding(.top, 4)
            if rows.isEmpty {
                Text("None yet.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            } else {
                Card {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { n, item in
                        if n > 0 { RowLine() }
                        if let food = draft.foods.first(where: { $0.id == item.foodID }) {
                            PlanRow(title: food.name, detail: item.text(food: food, section: draft.section),
                                    problem: item.amount.servings(of: food) == nil ? "The food no longer lists this amount. Tap to fix it." : nil) { open(.schedule(item)) }
                        }
                    }
                }
            }
            Button("Add \(kind.title.lowercased())") { open(.schedule(nil, kind: kind)) }.buttonStyle(OutlineButton())
        }
    }
}

private struct FoodTiles: View {
    let foods: [Food]
    @Binding var selection: UUID?
    let detail: (Food) -> String?

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(foods) { food in
                Tile(title: food.name, detail: detail(food), icon: food.canSuggest ? "fork.knife" : "clock", isOn: selection == food.id) { selection = food.id }
            }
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
    @State private var foodID: UUID?
    @State private var servings: Double?

    init(draft: RaceDraft, pick: CaffeinePick?, back: @escaping () -> Void, save: @escaping (CaffeinePick) -> Void, delete: @escaping () -> Void) {
        self.draft = draft; self.back = back; self.save = save; self.delete = delete
        isNew = pick == nil
        _pick = State(initialValue: pick ?? draft.firstCaffeinePick())
        _foodID = State(initialValue: pick?.foodID ?? (draft.caffeineFoods.count == 1 ? draft.caffeineFoods[0].id : nil))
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

    private var isValid: Bool { foodID != nil && !draft.isTooEarly(pick) && (servings.map { $0 > 0 && $0 <= 20 } ?? false) }

    private func dayName(_ day: Int) -> String {
        var p = pick
        p.day = day
        guard let date = draft.date(of: p) else { return "Day \(day + 1)" }
        var style = Date.FormatStyle.dateTime.weekday(.wide).month(.abbreviated).day()
        style.timeZone = draft.timeZone()
        return date.formatted(style)
    }

    var body: some View {
        SetupPage(title: isNew ? "Add caffeine" : "Edit caffeine", back: back) {
            Field(label: "What time?") { DatePicker("What time?", selection: time, displayedComponents: .hourAndMinute).labelsHidden() }
                .environment(\.timeZone, .gmt).environment(\.calendar, raceClock).environment(\.colorScheme, .light)
            Field(label: "What day?") {
                Picker("What day?", selection: $pick.day) {
                    ForEach(0..<max(7, pick.day + 1), id: \.self) { Text(dayName($0)).tag($0) }
                }
                .labelsHidden().pickerStyle(.menu)
            }
            if draft.isTooEarly(pick) { Text("Nothing is planned before \(draft.section) 2. Pick a later time or day.").font(.yard(13.5, bold: true)) }
            Text("What").font(.yard(14.5, bold: true))
            FoodTiles(foods: draft.caffeineFoods, selection: $foodID) { $0.label[.caffeine].map { "\(short($0)) mg each" } }
            StepField(label: "How many servings", step: 1, least: 1, value: $servings)
            if !isNew { Button("Delete this time", action: delete).buttonStyle(OutlineButton()) }
        } footer: {
            Button("Save") {
                guard let foodID, let servings else { return }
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
    let addFood: () -> Void
    /// Set when opened from a category, so only that category's foods are listed.
    private let kind: SupplementKind?
    @State private var foodID: UUID?
    @State private var byServing = true
    @State private var nutrient = Nutrient.sodium
    @State private var amount: Double?
    @State private var often = Often.loops
    @State private var every: Double?
    @State private var first: Double? = 2
    @State private var only = ""
    @State private var place = ScheduledItem.Place.atStop

    init(draft: RaceDraft, item: ScheduledItem?, kind: SupplementKind? = nil, back: @escaping () -> Void, save: @escaping (ScheduledItem) -> Void,
         delete: @escaping () -> Void, addFood: @escaping () -> Void) {
        self.draft = draft; original = item; self.kind = kind; self.back = back; self.save = save; self.delete = delete; self.addFood = addFood
        guard let item else { return }
        _foodID = State(initialValue: item.foodID)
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
    /// Pills, powders and water first.
    private var foods: [Food] {
        if let kind { return draft.foods.filter { !$0.canSuggest && $0.kind == kind } }
        return draft.foods.filter { !$0.canSuggest } + draft.foods.filter(\.canSuggest)
    }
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
        SetupPage(title: original == nil ? "Set a schedule" : "Edit schedule", back: back) {
            heading("What")
            FoodTiles(foods: foods, selection: $foodID) { $0.serving.flatMap { $0.isEmpty ? nil : $0 } }
            Button(kind.map { "Add \($0.title.lowercased())" } ?? "Add a food", action: addFood).buttonStyle(OutlineButton())
            if food != nil {
                heading("How much each time")
                if !nutrients.isEmpty {
                    Segments(options: [("By serving", true), ("By amount", false)], selection: $byServing)
                }
                if byServing || nutrients.isEmpty {
                    StepField(label: "Servings", step: 1, value: $amount)
                } else {
                    Field(label: "Of what") {
                        Picker("Of what", selection: $nutrient) { ForEach(nutrients, id: \.self) { Text($0.title).tag($0) } }.labelsHidden().pickerStyle(.menu)
                    }
                    .environment(\.colorScheme, .light)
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
                if let item, let food { Text(item.text(food: food, section: section)).font(.yard(14.5, bold: true)).padding(.top, 4) }
            }
            if original != nil { Button("Delete from schedule", action: delete).buttonStyle(OutlineButton()) }
        } footer: {
            Button("Save") { if let item { save(item) } }.buttonStyle(MainButton()).disabled(item == nil)
        }
        .onChange(of: foodID) { if !nutrients.contains(nutrient) { nutrient = nutrients.first ?? .sodium; byServing = byServing || nutrients.isEmpty } }
        .onChange(of: byServing) { amount = nil }
        .onChange(of: nutrient) { if !byServing { amount = nil } }
    }

    private func heading(_ text: String) -> some View { Text(text).font(.yard(16, bold: true)).padding(.top, 4) }
    private func muted(_ text: String) -> some View { Text(text).font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk)) }
    private func warning(_ text: String) -> some View { Text(text).font(.yard(13.5, bold: true)) }
}
