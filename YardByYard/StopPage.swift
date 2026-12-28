import SwiftUI
import YardCore

private func whole(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0))) }

/// Carbs and sodium for one loop against its goals.
struct GoalBars: View {
    @Environment(\.theme) private var theme
    let book: RaceBook
    let loop: Int

    var body: some View {
        let total = book.log.total(inLoop: loop, foods: book.foods), goal = book.plan.goal(forLoop: loop)
        Card {
            HStack(alignment: .top, spacing: 18) {
                part("Carbs", "g", total.nutrients.carbs, goal?.carbs)
                part("Sodium", "mg", total.nutrients.sodium, goal?.sodium)
            }
            .padding(.vertical, 10)
            let missing = book.incompleteFoods(inLoop: loop)
            if !missing.isEmpty {
                Text("Not counting everything in \(missing.formatted(.list(type: .and))). Some nutrition is missing.")
                    .font(.yard(13, bold: true)).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 10)
            }
        }
    }

    private func part(_ name: String, _ unit: String, _ have: Double, _ goal: Double?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(goal == nil ? name : "\(name) goal").font(.yard(14, bold: true))
            (Text(whole(goal ?? have)).font(.yard(27, bold: true, as: .title)) + Text(" \(unit)").font(.yard(15, bold: true))).lineLimit(1).minimumScaleFactor(0.6)
            if let goal {
                GeometryReader { bar in
                    Capsule().fill(Color(theme.bar)).frame(width: bar.size.width * min(1, goal > 0 ? have / goal : 1))
                }
                .frame(height: 12).background(Color(theme.line), in: .capsule).clipShape(.capsule)
                Text(have > 0 ? "\(whole(have)) \(unit) logged" : "Nothing logged yet").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            } else {
                Text("logged").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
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
    @State private var picks = false
    @State private var addsNote = false
    @State private var isReady = false

    private var section: String { book.race.tracking.section }
    private var due: [DueItem] { book.stillDue(inLoop: loop) }
    private var dueAmounts: [UUID: Double] { due.reduce(into: [:]) { $0[$1.foodID, default: 0] += $1.servings ?? 0 }.filter { $0.value > 0 } }

    var body: some View {
        let logged = book.log.entries(inLoop: loop)
        RacePage(title: "\(section.capitalized) \(loop)") {
            if loop == book.log.currentLoop, let rest = book.breakNow(at: now) { BreakLine(book: book, rest: rest) }
            GoalBars(book: book, loop: loop)
            if book.plan.goal(forLoop: loop) != nil, !book.hasLoggedFood(inLoop: loop) { suggestion }
            if book.hasLoggedFood(inLoop: loop) { loggedCard(logged) }
            HStack(spacing: 10) {
                if let ideas, ideas.count > 1, !book.hasLoggedFood(inLoop: loop) { Button("Show another") { shown += 1 }.buttonStyle(OutlineButton()) }
                Button("Let me pick") { picks = true }.buttonStyle(OutlineButton())
            }
            // Only scheduled items so far: kept below, so the suggestion and its buttons don't move.
            if !logged.isEmpty, !book.hasLoggedFood(inLoop: loop) { loggedCard(logged) }
            if logged.isEmpty, !book.race.advancesByClock {
                Button("Athlete isn't in yet") { model.undoArrival(book, into: loop) }
                    .font(.yard(14, bold: true)).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Color(theme.mutedInk))
            }
            feelingSection
        } footer: {
            if !due.isEmpty { dueLine }
            Button("Done") { model.closeStop(book) }.buttonStyle(MainButton())
        }
        // A second tap on "Athlete is in" would otherwise land on the Log button that appears in its place.
        .allowsHitTesting(isReady)
        .task { try? await Task.sleep(for: .milliseconds(500)); isReady = true }
        .task(id: book) {
            let book = book, loop = loop
            let found = await Task.detached { book.suggestions(forLoop: loop) }.value
            if !Task.isCancelled { if found != ideas { shown = 0 }; ideas = found }
        }
        .sheet(isPresented: $picks) { PickSheet(book: book, loop: loop).environment(\.theme, theme) }
        .sheet(isPresented: $addsNote) { NoteSheet(book: book, loop: loop).environment(\.theme, theme) }
    }

    @ViewBuilder private var suggestion: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                if let ideas, !ideas.isEmpty {
                    let idea = ideas[shown % ideas.count], covered = book.covered(inLoop: loop)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(idea.meetsGoals ? "To reach the goals" : "Next closest to the goals").font(.yard(13.5)).foregroundStyle(Color(theme.cardMutedInk))
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(suggestedLines(idea), id: \.self) { line in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("•").font(.yard(20, bold: true))
                                    Text(line).font(.yard(19, bold: true, as: .title2))
                                }
                            }
                        }
                        .padding(.vertical, 2)
                        Text("\(section.capitalized) total: \(LoopGoal(carbs: covered.carbs + idea.adds.carbs, sodium: covered.sodium + idea.adds.sodium).text)")
                            .font(.yard(13.5)).foregroundStyle(Color(theme.cardMutedInk))
                    }
                    .accessibilityElement(children: .combine)
                    Button("Log this") { model.log(idea.servings.mapValues(Double.init), in: book, loop: loop) }.buttonStyle(MainButton(onCard: true))
                } else if ideas != nil {
                    let left = (book.plan.goal(forLoop: loop)?.carbs ?? 0) - book.covered(inLoop: loop).carbs
                    Text(left < 8 ? "The scheduled items cover the carbs for this \(section)." : "None of your foods add up to these goals.").font(.yard(14.5))
                } else { ProgressView().frame(maxWidth: .infinity) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
        }
    }

    /// How the athlete is feeling. Placed high on the screen, since it changes the suggestion below.
    @ViewBuilder private var feelingSection: some View {
        let notes = book.log.notes(inLoop: loop)
        VStack(alignment: .leading, spacing: 8) {
            Text("How are you feeling?").font(.yard(16, bold: true))
            if !notes.isEmpty {
                Card {
                    ForEach(notes) { note in
                        HStack {
                            Text((note.feelings.map(\.rawValue) + (note.text.isEmpty ? [] : [note.text])).joined(separator: ". ")).font(.yard(14.5))
                            Spacer()
                            Button("Remove") { model.removeNote(note.id, in: book) }.font(.yard(14, bold: true)).frame(minHeight: 44).accessibilityLabel("Remove note")
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            Button("Add how you feel") { addsNote = true }.buttonStyle(OutlineButton())
        }
    }

    /// One line per food, such as "2 × Gel" or "Banana".
    private func suggestedLines(_ idea: Suggestion) -> [String] {
        idea.servings.compactMap { id, n in book.foods[id].map { n > 1 ? "\(n) × \($0.name)" : $0.name } }.sorted()
    }

    private func loggedCard(_ logged: [Entry]) -> some View {
        let last = book.amounts(book.lastBatch(inLoop: loop)), all = book.amounts(logged)
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Logged for \(section) \(loop)").font(.yard(13.5)).foregroundStyle(Color(theme.cardMutedInk))
                    Text(book.names(all)).font(.yard(18, bold: true))
                }
                .accessibilityElement(children: .combine)
                Button(last == all ? "Undo" : "Undo \(book.names(last))") { model.undoLast(in: book, loop: loop) }.buttonStyle(OutlineButton(onCard: true))
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
        }
    }

    private var dueLine: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Also on this \(section):").font(.yard(13.5))
                Text(dueAmounts.isEmpty ? "" : book.names(dueAmounts)).font(.yard(14.5, bold: true))
                let unknown = due.filter { $0.servings == nil }.compactMap { book.foods[$0.foodID]?.name }
                if !unknown.isEmpty { Text("\(unknown.joined(separator: ", ")): amount not listed").font(.yard(13)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if !dueAmounts.isEmpty {
                Button("Log") { model.log(dueAmounts, in: book, loop: loop) }.buttonStyle(MainButton(onCard: true)).frame(width: 96).accessibilityLabel("Log scheduled items")
            }
        }
        .foregroundStyle(Color(theme.cardInk))
        .padding(12)
        .background(Color(theme.card), in: .rect(cornerRadius: 18))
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
        book.foods.values.sorted { ($0.canSuggest ? 0 : 1, $0.isFavorite ? 0 : 1, $0.name) < ($1.canSuggest ? 0 : 1, $1.isFavorite ? 0 : 1, $1.name) }
    }
    private var total: Nutrients {
        counts.reduce(isLate ? book.log.total(inLoop: loop, foods: book.foods).nutrients : book.covered(inLoop: loop)) { sum, pick in sum + (book.foods[pick.key]?.label.known ?? Nutrients()) * pick.value }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(isLate ? "Add to \(section) \(loop)" : "Let me pick").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                    Text("\(section.capitalized) total: \(LoopGoal(carbs: total.carbs, sodium: total.sodium).text)").font(.yard(14.5))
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
                    if !name.isEmpty { Text("Logged as 1 serving. You can add its nutrition later in Foods.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk)) }
                }
                .padding(18)
            }
            VStack(spacing: 4) {
                Button("Log") {
                    model.log(counts, typed: name, in: book, loop: loop)
                    dismiss()
                }
                .buttonStyle(MainButton()).disabled(counts.isEmpty && name.isEmpty).accessibilityLabel("Log these")
                Button("Back") { dismiss() }.font(.yard(15, bold: true)).frame(minHeight: 44)
            }
            .padding(.horizontal, 18).padding(.top, 10)
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
    }

    private func row(_ food: Food) -> some View {
        let n = counts[food.id] ?? 0
        func set(_ value: Double) { counts[food.id] = value > 0 ? value : nil }
        return HStack(spacing: 8) {
            Text(food.name).font(.yard(14.5, bold: true)).frame(maxWidth: .infinity, alignment: .leading)
            nudge("minus", "Less: \(food.name)") { set(n - 1) }.opacity(n == 0 ? 0.35 : 1).disabled(n == 0)
            Text(whole(n)).font(.yard(17, bold: true)).frame(minWidth: 28).accessibilityLabel("\(whole(n)) \(food.name)")
            nudge("plus", "More: \(food.name)") { set(min(20, n + 1)) }
        }
        .padding(.vertical, 6)
    }

    private func nudge(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).frame(width: 50, height: 48)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(theme.cardMutedInk), lineWidth: 1.5))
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
    @State private var feelings: Set<Feeling> = []
    @State private var text = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Add a note").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Text("How does the athlete feel?").font(.yard(14.5))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Feeling.allCases, id: \.self) { f in
                        let isOn = feelings.contains(f)
                        Button { if isOn { feelings.remove(f) } else { feelings.insert(f) } } label: {
                            Text(f.rawValue).font(.yard(14.5, bold: true)).frame(maxWidth: .infinity, minHeight: 50)
                                .foregroundStyle(Color(isOn ? theme.onAccent : theme.cardInk))
                                .background(Color(isOn ? theme.accent : theme.card), in: .rect(cornerRadius: 16))
                        }
                        .buttonStyle(StillButton()).accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                Field(label: "Note") {
                    TextField("Note", text: $text, prompt: Text("Wants salty food next").foregroundStyle(Color(theme.cardMutedInk))).submitLabel(.done).accessibilityLabel("Note")
                }
                let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
                Button("Save note") {
                    model.addNote(words, Feeling.allCases.filter(feelings.contains), in: book, loop: loop)
                    dismiss()
                }
                .buttonStyle(MainButton()).disabled(words.isEmpty && feelings.isEmpty)
                Button("Cancel") { dismiss() }.font(.yard(15, bold: true)).frame(maxWidth: .infinity, minHeight: 44)
            }
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
