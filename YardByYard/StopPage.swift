import SwiftUI
import YardCore

private func whole(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0))) }

/// The goals for the loop the crew is getting ready for, small and first on the Race tab.
struct GoalStrip: View {
    @Environment(\.theme) private var theme
    @Environment(\.tightness) private var tightness
    let book: RaceBook
    let loop: Int

    var body: some View {
        if let goal = book.plan.goal(forLoop: loop) {
            let had = book.log.total(inLoop: loop, foods: book.foods).nutrients, unit = FluidUnit.current
            Card {
                VStack(alignment: .leading, spacing: tightness > 1 ? 2 : 6) {
                    Text("Goals for \(book.race.tracking.section) \(loop)").font(.yard(tightness > 1 ? 13 : 16, bold: true)).accessibilityAddTraits(.isHeader)
                    HStack(alignment: .top, spacing: 8) {
                        part("Carbs", "g", goal.carbs, had.carbs)
                        part("Sodium", "mg", goal.sodium, had.sodium)
                        if let fluids = goal.fluids { part("Fluids", unit.title, unit.shown(fluids), unit.shown(had.fluids)) }
                    }
                    let missing = book.incompleteFoods(inLoop: loop)
                    if !missing.isEmpty {
                        Text("Not counting everything in \(missing.formatted(.list(type: .and))). Some nutrition is missing.").font(.yard(13, bold: true))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, [8, 4, 1, 0, 0][tightness])
            }
        }
    }

    private func part(_ name: String, _ unit: String, _ goal: Double, _ had: Double) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            Text("\(whole(goal)) \(unit)").font(.yard([26, 20, 20, 16, 16][tightness], bold: true)).lineLimit(1).minimumScaleFactor(0.6)
            if had >= 0.5 { Text("\(whole(had)) logged").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

extension Suggestion {
    /// One line per food, such as "2 × Gel" or "Banana".
    func lines(_ book: RaceBook) -> [String] { servings.map { book.names([$0.key: Double($0.value)]) }.sorted() }
}

/// "Athlete is in". Keep this simple: crew uses it tired, in the dark and in a hurry. New features don't go here by default.
struct StopPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    let loop: Int
    let now: Date
    @State private var ideas: [Suggestion]?
    @State private var shown = 0
    /// Rows the athlete didn't take.
    @State private var skipped: Set<Row.ID> = []
    @State private var changesBottle = false
    @State private var picks = false
    @State private var addsNote = false
    @State private var isReady = false
    @State private var checksIn = false

    private struct Row: Identifiable {
        struct ID: Hashable { let food: UUID; let isScheduled: Bool }
        let id: ID
        let amount: Double
        let detail: String?
        /// Carried by the runner (gels, bottle) rather than eaten in the tent.
        var carried = false
    }

    private var section: String { book.race.tracking.section }
    private var idea: Suggestion? { ideas.flatMap { $0.isEmpty ? nil : $0[shown % $0.count] } }
    private var wantsFood: Bool { book.plan.goal(forLoop: loop) != nil && !book.hasLoggedFood(inLoop: loop) }

    private func byName(_ rows: [Row]) -> [Row] {
        func name(_ row: Row) -> String { book.foods[row.id.food]?.name ?? "" }
        return rows.sorted { name($0) < name($1) }
    }

    /// What to eat to reach the goals.
    private var foodRows: [Row] {
        wantsFood ? byName((idea?.servings ?? [:]).map { Row(id: .init(food: $0.key, isScheduled: false), amount: Double($0.value), detail: nil) }) : []
    }

    /// What the schedule calls for on this loop and isn't logged yet. Never mixed in with the food.
    private var scheduledRows: [Row] {
        var due: [UUID: (amount: Double, detail: String, carried: Bool)] = [:]
        for item in book.dueToCarry(inLoop: loop) {
            guard let servings = item.servings else { continue }
            due[item.foodID] = ((due[item.foodID]?.amount ?? 0) + servings, item.isCaffeine ? "Caffeine time" : item.place == .carried ? "Carry" : "Take before going out", item.place == .carried)
        }
        return byName(due.map { Row(id: .init(food: $0.key, isScheduled: true), amount: $0.value.amount, detail: $0.value.detail, carried: $0.value.carried) })
    }

    /// This loop's water, and what the schedule says to mix into it.
    private var bottleRows: [Row] {
        var due: [UUID: Double] = [:]
        for item in book.dueInBottle(inLoop: loop) { if let servings = item.servings { due[item.foodID, default: 0] += servings } }
        let mixed = due.map { id, n in Row(id: .init(food: id, isScheduled: true), amount: n, detail: book.foods[id]?.serving.flatMap { $0.isEmpty ? nil : n == 1 ? $0 : "\(short(n)) \u{00D7} \($0)" }, carried: true) }
        let water = book.needsBottle(inLoop: loop) ? book.plan.bottle.map { [Row(id: .init(food: Food.water.id, isScheduled: true), amount: $0 / FluidUnit.millilitersPerOunce, detail: nil, carried: true)] } ?? [] : []
        return water + byName(mixed)
    }

    var body: some View {
        let logged = book.log.entries(inLoop: loop)
        // The back arrow returns to the race screen. Nothing is logged or undone by it.
        // Fits on one screen: the food card takes the spare height, so nothing sits empty above the footer.
        let checkInButton = AnyView(Button { checksIn = true } label: { Pill { Text("Check-in") } }.buttonStyle(.plain).accessibilityLabel("Check-in"))
        RacePage(title: "\(section.capitalized) \(loop)", fits: true, back: { model.closeStop(book) }, corner: checkInButton) { EmptyView() } content: {
            if loop == book.log.currentLoop, let rest = book.breakNow(at: now) { BreakLine(book: book, rest: rest) }
            stopList
            actions
            if !logged.isEmpty { loggedCard(logged) }
            loopTotal
            typedNotes
        } footer: {
            // Ticked items are logged, unticked ones are skipped. With nothing ticked, it just closes.
            if hasTicks {
                Button("Log and done") { logAndClose() }.buttonStyle(MainButton())
            } else {
                Button("Done") { model.closeStop(book) }.buttonStyle(MainButton())
            }
        }
        // A second tap on "Athlete is in" would otherwise land on a button that appears in its place.
        .allowsHitTesting(isReady)
        .task { try? await Task.sleep(for: .milliseconds(500)); isReady = true }
        .task(id: book) {
            let book = book, loop = loop
            let found = await Task.detached { book.suggestions(forLoop: loop) }.value
            if !Task.isCancelled { if found != ideas { show(0) }; ideas = found }
        }
        .sheet(isPresented: $checksIn) { CheckInSheet(book: book, loop: loop).environment(\.theme, theme) }
        .sheet(isPresented: $picks) { PickSheet(book: book, loop: loop).environment(\.theme, theme) }
        .sheet(isPresented: $addsNote) { NoteSheet(book: book, loop: loop).environment(\.theme, theme) }
    }

    /// A new suggestion starts with everything ticked. Scheduled items keep their ticks.
    private func show(_ n: Int) { shown = n; skipped = skipped.filter(\.isScheduled) }

    private func taken(_ rows: [Row]) -> [Row] { rows.filter { !skipped.contains($0.id) } }
    private func nutrients(_ rows: [Row]) -> Nutrients { rows.reduce(Nutrients()) { $0 + (book.foods[$1.id.food]?.towardGoals ?? Nutrients()) * $1.amount } }

    private func small(_ text: String) -> some View { Text(text).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }

    /// Label above a group of rows in the stop list.
    private func group(_ text: String) -> some View {
        Text(text).font(.yard(13, bold: true)).textCase(.uppercase).foregroundStyle(Color(theme.cardMutedInk)).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }

    /// Everything for this stop in one list: what to eat, what the schedule calls for, and what goes in the bottle.
    /// Everything starts ticked. Untick what the runner skipped; "Log and done" logs only what stays ticked.
    @ViewBuilder private var stopList: some View {
        let rows = foodRows + scheduledRows + bottleRows
        let due = book.dueToCarry(inLoop: loop) + book.dueInBottle(inLoop: loop)
        let unknown = due.filter { $0.servings == nil }.compactMap { book.foods[$0.foodID]?.name }
        let needsWater = book.needsBottle(inLoop: loop)
        if !rows.isEmpty || needsWater || wantsFood {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("Eat and take").font(.yard(16, bold: true)).accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 4)
                        if wantsFood, let ideas, ideas.count > 1 {
                            Button { show(shown + 1) } label: { Pill { Text("Different food combo") } }.buttonStyle(.plain)
                        }
                    }
                    if wantsFood, ideas == nil { ProgressView().frame(maxWidth: .infinity) }
                    if wantsFood, let idea {
                        small(idea.meetsGoals ? "To reach the goals" : "Next closest to the goals")
                    } else if wantsFood, ideas != nil {
                        let left = (book.plan.goal(forLoop: loop)?.carbs ?? 0) - book.covered(inLoop: loop).carbs
                        Text(left < 8 ? "The scheduled items cover the carbs for this \(section)." : "None of your foods add up to these goals.").font(.yard(16))
                    }
                    let tent = rows.filter { !$0.carried }, carry = rows.filter(\.carried)
                    if !tent.isEmpty {
                        group("In the tent")
                        ForEach(tent) { tick($0) }
                    }
                    if !carry.isEmpty || needsWater {
                        group("Carry with them")
                        ForEach(carry) { tick($0) }
                    }
                    if !unknown.isEmpty { Text("\(unknown.joined(separator: ", ")): amount not listed. Use Let me pick.").font(.yard(13)) }
                    if needsWater {
                        small(book.hasPlainBottle(inLoop: loop) ? "Plain water. The schedule adds nothing on this \(section)." : "Bottle: put in the bottle")
                        if book.plan.bottle == nil || changesBottle {
                            BottleField(milliliters: Binding { book.plan.bottle } set: { changesBottle = true; model.setBottle($0, of: book) })
                            small("Kept for every \(section) after this one.")
                        } else {
                            Button("Change bottle size") { changesBottle = true }.buttonStyle(SecondButton())
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// Let me pick and Add a note, side by side.
    private var actions: some View {
        HStack(spacing: 8) {
            Button("Let me pick") { picks = true }.buttonStyle(SecondButton()).frame(maxWidth: .infinity)
            Button("Add a note") { addsNote = true }.buttonStyle(SecondButton()).frame(maxWidth: .infinity)
        }
    }

    /// Anything still ticked, so the footer knows to log and not just close.
    private var hasTicks: Bool { !taken(foodRows + scheduledRows + bottleRows).isEmpty }

    /// Logs the food and schedule items that stay ticked, then the bottle, then closes the stop.
    private func logAndClose() {
        let food = taken(foodRows + scheduledRows)
        if !food.isEmpty {
            model.log(food.reduce(into: [:]) { $0[$1.id.food, default: 0] += $1.amount }, in: book, loop: loop)
        }
        let bottle = taken(bottleRows)
        if !bottle.isEmpty {
            changesBottle = false
            let water = bottle.first { $0.id.food == Food.water.id }?.amount ?? 0
            model.logBottle(bottle.filter { $0.id.food != Food.water.id }.reduce(into: [:]) { $0[$1.id.food, default: 0] += $1.amount },
                            milliliters: water * FluidUnit.millilitersPerOunce, in: book, loop: loop)
        }
        model.closeStop(book)
    }

    /// Everything logged and ticked, against the goals.
    @ViewBuilder private var loopTotal: some View {
        let rows = foodRows + scheduledRows + bottleRows
        if !rows.isEmpty, let goal = book.plan.goal(forLoop: loop) {
            let sum = book.log.total(inLoop: loop, foods: book.foods).nutrients + nutrients(taken(rows))
            let powder = book.bottleCarbs(inLoop: loop) + book.bottleCarbs(taken(rows).reduce(into: [:]) { $0[$1.id.food, default: 0] += $1.amount })
            Text("\(section.capitalized) total: \(whole(sum.carbs)) of \(whole(goal.carbs)) g carbs, \(whole(sum.sodium)) of \(whole(goal.sodium)) mg sodium\(powder > 0 ? ". The bottle adds \(whole(powder)) g carbs of its own." : "")")
                .font(.yard(13)).foregroundStyle(Color(theme.mutedInk))
        }
    }

    private func tick(_ row: Row) -> some View {
        let isOn = !skipped.contains(row.id)
        return Button { if isOn { skipped.insert(row.id) } else { skipped.remove(row.id) } } label: {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle").font(.system(size: 26)).foregroundStyle(Color(isOn ? theme.accent : theme.cardMutedInk))
                VStack(alignment: .leading, spacing: 1) {
                    Text(book.names([row.id.food: row.amount])).font(.yard(16, bold: true))
                    if let detail = row.detail { Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 46).contentShape(.rect)
        }
        .buttonStyle(StillButton()).accessibilityElement(children: .combine).accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func loggedCard(_ logged: [Entry]) -> some View {
        let last = book.amounts(book.lastBatch(inLoop: loop)), all = book.amounts(logged)
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Logged for \(section) \(loop)").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    Text(book.names(all)).font(.yard(16, bold: true))
                }
                .accessibilityElement(children: .combine)
                Button(last == all ? "Undo" : "Undo \(book.names(last))") { model.undoLast(in: book, loop: loop) }.buttonStyle(SecondButton())
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
        }
    }

    /// Notes already typed for this loop. Adding one is under Add a note, above.
    @ViewBuilder private var typedNotes: some View {
        let typed = book.log.notes(inLoop: loop).filter { !$0.text.isEmpty }
        if !typed.isEmpty {
            Card {
                ForEach(typed) { note in
                    if note.id != typed.first?.id { RowLine() }
                    HStack {
                        Text(note.text).font(.yard(16))
                        Spacer()
                        Button("Remove") { model.removeNote(note.id, in: book) }.font(.yard(13, bold: true)).frame(minHeight: 44).accessibilityLabel("Remove note")
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

/// Peed this section and how the athlete feels. Opened from the corner of the stop page, so the food stays on the main screen.
struct CheckInSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    let loop: Int
    /// The newest copy, so the chips update as they're tapped.
    private var latest: RaceBook { model.books.first { $0.id == book.id } ?? book }

    var body: some View {
        let current = latest, having = current.feelings(inLoop: loop), answer = current.log.peed(inLoop: loop)
        VStack(alignment: .leading, spacing: 14) {
            Text("Check-in").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
            Text("Peed this \(current.race.tracking.section)?").font(.yard(16, bold: true))
            HStack(spacing: 8) {
                // A second tap takes the answer back.
                Chip(title: "Yes", isOn: answer == true) { model.setPeed(answer == true ? nil : true, in: current, loop: loop) }
                Chip(title: "No", isOn: answer == false) { model.setPeed(answer == false ? nil : false, in: current, loop: loop) }
            }
            Text("How's \(model.athleteName(in: current) ?? "the athlete")?").font(.yard(16, bold: true))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Feeling.shown, id: \.self) { f in Chip(title: f.title, isOn: having.contains(f), isSmall: true) { model.toggle(f, in: current, loop: loop) } }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color(theme.ink))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(theme.background).ignoresSafeArea())
        .presentationDetents([.medium])
    }
}

/// For anything other than the suggestion: how many of each food, something new, or a note.
struct PickSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    let loop: Int
    /// Adding from the Log, where scheduled items that were never logged aren't still to come.
    var isLate = false
    @State private var counts: [UUID: Double] = [:]
    @State private var typed = ""

    /// The newest copy, because a note may have been added since this opened.
    private var current: RaceBook { model.books.first { $0.id == book.id } ?? book }
    private var name: String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var section: String { book.race.tracking.section }
    private var foods: [Food] {
        book.foods.values.filter { $0.id != Food.water.id }.sorted { ($0.canSuggest ? 0 : 1, $0.isFavorite ? 0 : 1, $0.name) < ($1.canSuggest ? 0 : 1, $1.isFavorite ? 0 : 1, $1.name) }
    }
    private var total: Nutrients {
        counts.reduce(isLate ? book.log.total(inLoop: loop, foods: book.foods).nutrients : book.covered(inLoop: loop)) { sum, pick in sum + (book.foods[pick.key]?.towardGoals ?? Nutrients()) * pick.value }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(isLate ? "Add to \(section) \(loop)" : "Let me pick").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                    Text("\(section.capitalized) total: \(LoopGoal(carbs: total.carbs, sodium: total.sodium).text)").font(.yard(16))
                    Card {
                        ForEach(foods) { food in
                            if food.id != foods.first?.id { RowLine() }
                            row(food)
                        }
                    }
                    Field(label: "Not on the list? Type it") {
                        TextField("Not on the list? Type it", text: $typed, prompt: Text("Quesadilla").foregroundStyle(Color(theme.cardMutedInk)))
                            .submitLabel(.done).accessibilityLabel("Not on the list? Type it")
                    }
                    if !name.isEmpty { Text("Logged as 1 serving. You can add its nutrition later in Foods.").font(.yard(13)).foregroundStyle(Color(theme.mutedInk)) }
                }
                .padding(18)
            }
            VStack(spacing: 4) {
                Button("Log") {
                    model.log(counts, typed: name, in: book, loop: loop)
                    dismiss()
                }
                .buttonStyle(MainButton()).disabled(counts.isEmpty && name.isEmpty).accessibilityLabel("Log these")
                Button("Back") { dismiss() }.font(.yard(16, bold: true)).frame(minHeight: 44)
            }
            .padding(.horizontal, 16).padding(.top, 10)
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
    }

    private func row(_ food: Food) -> some View {
        let n = counts[food.id] ?? 0
        func set(_ value: Double) { counts[food.id] = value > 0 ? value : nil }
        return HStack(spacing: 8) {
            Text(food.name).font(.yard(16, bold: true)).frame(maxWidth: .infinity, alignment: .leading)
            nudge("minus", "Less: \(food.name)") { set(n - 1) }.opacity(n == 0 ? 0.35 : 1).disabled(n == 0)
            Text(whole(n)).font(.yard(16, bold: true)).frame(minWidth: 28).accessibilityLabel("\(whole(n)) \(food.name)")
            nudge("plus", "More: \(food.name)") { set(min(20, n + 1)) }
        }
        .padding(.vertical, 6)
    }

    private func nudge(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).frame(width: 50, height: 48)
                .foregroundStyle(Color(theme.onChoice)).background(ButtonShape())
        }
        .buttonStyle(StillButton()).accessibilityLabel(label)
    }
}

struct NoteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    let loop: Int
    @State private var text = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Add a note").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Field(label: "Anything worth remembering") {
                    TextField("", text: $text, axis: .vertical)
                        .lineLimit(3...6).padding(.vertical, 10).accessibilityLabel("Note").focused($isTyping)
                }
                Button("Save note") {
                    model.addNote(words, [], in: book, loop: loop)
                    dismiss()
                }
                .buttonStyle(MainButton()).disabled(words.isEmpty)
                Button("Cancel") { dismiss() }.font(.yard(16, bold: true)).frame(maxWidth: .infinity, minHeight: 44)
            }
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .onAppear { isTyping = true }
    }
}
