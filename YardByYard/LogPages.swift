import SwiftUI
import YardCore

private func whole(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0))) }

/// One macro for every loop, with the goal marked. Every bar has its number, so nothing depends on color.
struct LoopChart: View {
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var nutrient = Nutrient.carbs

    private var section: String { book.race.tracking.section }

    var body: some View {
        let rows = book.chart(nutrient, at: now)
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Nutrient.formOrder, id: \.self) { n in
                    Chip(title: n.title, isOn: n == nutrient, hugs: true, minHeight: 44) { nutrient = n }
                }
            }
        }
        .scrollIndicators(.hidden)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(nutrient.title) per \(section)\(nutrient.unit.isEmpty ? "" : ", \(nutrient.unit)")").font(.yard(16, bold: true))
                if rows.contains(where: { $0.goal != nil }) { note("The line marks the goal.") }
                if nutrient == .carbs, book.raceBottleCarbs() > 0 { note("Carbs in the bottle aren't counted here.") }
                if rows.isEmpty { note("Nothing to show yet. This fills in from \(section) 2.") }
                let top = max(1, rows.map { max($0.amount, $0.goal ?? 0) }.max() ?? 1) * 1.05
                // Every row leaves the same room for its texts, so the bars share one scale.
                let widest = rows.map(amount).max { $0.count < $1.count } ?? ""
                ForEach(rows, id: \.loop) { bar($0, top, widest, "\(section.capitalized) \(rows.last?.loop ?? 1)") }
                if rows.contains(where: { $0.mayBeMore && $0.amount > 0 }) { note("+ means a food's label didn't list it, so there may be more.") }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
        }
    }

    private func note(_ text: String) -> some View { Text(text).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }

    private func amount(_ row: ChartRow) -> String { nutrient.text(row.amount, mayBeMore: row.mayBeMore, withUnit: false) }

    private func bar(_ row: ChartRow, _ top: Double, _ widest: String, _ longestName: String) -> some View {
        HStack(spacing: 10) {
            Text(longestName).font(.yard(13)).fixedSize().hidden().overlay(alignment: .leading) { Text("\(section.capitalized) \(row.loop)").font(.yard(13)).fixedSize() }
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color(theme.line)).frame(height: 1)
                    UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4).fill(Color(theme.bar))
                        .frame(width: space.size.width * row.amount / top, height: 16)
                    if let goal = row.goal {
                        Rectangle().fill(Color(theme.cardInk)).frame(width: 3, height: 24)
                            .overlay(Rectangle().stroke(Color(theme.card), lineWidth: 1))
                            .offset(x: space.size.width * goal / top - 1.5)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 24)
            Text(widest).font(.yard(13, bold: true)).fixedSize().hidden().overlay(alignment: .trailing) { Text(amount(row)).font(.yard(13, bold: true)).fixedSize() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(section.capitalized) \(row.loop): \(nutrient.text(row.amount, mayBeMore: row.mayBeMore))\(row.goal.map { ", goal \(whole($0))" } ?? "")")
    }
}

/// One short card per loop, newest first: the carbs taken in and what they came from. Edit opens the rest.
struct LoopCards: View {
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var editing: LoopNumber?

    struct LoopNumber: Identifiable { let id: Int }

    var body: some View {
        // Lazy, because a long race has many of these.
        LazyVStack(spacing: 12) {
            ForEach((1...book.lastLoop(at: now)).reversed(), id: \.self) { loop in card(loop) }
        }
        .sheet(item: $editing) { LoopEditor(original: book, loop: $0.id).environment(\.theme, theme) }
    }

    private func card(_ loop: Int) -> some View {
        let section = book.race.tracking.section, entries = book.log.entries(inLoop: loop), bottle = book.bottleCarbs(inLoop: loop)
        let total = book.log.total(inLoop: loop, foods: book.foods), notes = book.log.notes(inLoop: loop).map(\.shown)
        return Card {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(section.capitalized) \(loop)").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    if entries.isEmpty { Text("Nothing logged").font(.yard(16, bold: true)) } else {
                        Text("\(Nutrient.carbs.text(total.nutrients.carbs, mayBeMore: book.mayBeMore(.carbs, total.missing[.carbs]))) carbs").font(.yard(26, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
                        if bottle > 0 { Text("Plus \(whole(bottle)) g in the bottle").font(.yard(13, bold: true)) }
                        Text(book.names(book.amounts(entries))).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    }
                    if !notes.isEmpty { Text(notes.joined(separator: ". ")).font(.yard(13)) }
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                Button("Edit") { editing = LoopNumber(id: loop) }.buttonStyle(CardButton()).accessibilityLabel("Edit \(section) \(loop)")
            }
            .padding(.vertical, 9)
        }
    }
}

extension Note {
    var shown: String { (feelings.map(\.title) + (text.isEmpty ? [] : [text])).joined(separator: ". ") }
}

/// Everything about one loop, and the place to add to it or fix it.
struct LoopEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let original: RaceBook
    let loop: Int
    @State private var fixing: Entry?
    @State private var fixingTimes: LoopTimes?
    @State private var adds = false
    @State private var addsNote = false

    /// The newest copy, so a fix shows right away.
    private var book: RaceBook { model.books.first { $0.id == original.id } ?? original }
    private var section: String { book.race.tracking.section }

    var body: some View {
        let book = book, entries = book.log.entries(inLoop: loop), total = book.log.total(inLoop: loop, foods: book.foods)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Edit \(section) \(loop)").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                    Card {
                        if entries.isEmpty { Text("Nothing logged").font(.yard(16)).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10) }
                        ForEach(entries) { entry in
                            if entry.id != entries.first?.id { RowLine() }
                            PlanRow(title: book.names([entry.foodID: entry.amount]), detail: entry.loggedAt.raceText(book.race, time: true)) { fixing = entry }
                        }
                    }
                    Button("Add food or drink") { adds = true }.buttonStyle(SecondButton())
                    if let time = book.loopTimes(at: .now).first(where: { $0.loop == loop }) {
                        Card { PlanRow(title: time.running.map { "Time \(clockText($0))" } ?? "Time not recorded", detail: detail(time)) { fixingTimes = time } }
                    }
                    if !entries.isEmpty {
                        Card {
                            VStack(spacing: 4) {
                                ForEach(Nutrient.formOrder, id: \.self) { n in
                                    amount(n.title, n.text(total.nutrients[n], mayBeMore: book.mayBeMore(n, total.missing[n])))
                                    if n == .carbs, book.bottleCarbs(inLoop: loop) > 0 { amount("Carbs in the bottle, extra", n.text(book.bottleCarbs(inLoop: loop), mayBeMore: false)) }
                                }
                            }
                            .padding(.vertical, 9)
                        }
                    }
                    Text("Peed this \(section)?").font(.yard(16, bold: true))
                    let peed = book.log.peed(inLoop: loop)
                    HStack(spacing: 8) {
                        Chip(title: "Yes", isOn: peed == true) { model.setPeed(peed == true ? nil : true, in: book, loop: loop) }
                        Chip(title: "No", isOn: peed == false) { model.setPeed(peed == false ? nil : false, in: book, loop: loop) }
                    }
                    ForEach(book.log.notes(inLoop: loop)) { note in
                        Card {
                            HStack {
                                Text(note.shown).font(.yard(16))
                                Spacer()
                                Button("Remove") { model.removeNote(note.id, in: book) }.font(.yard(13, bold: true)).frame(minHeight: 44).accessibilityLabel("Remove note")
                            }
                        }
                    }
                    Button("Add a note") { addsNote = true }.buttonStyle(SecondButton())
                }
                .padding(18)
            }
            Button("Done") { dismiss() }.buttonStyle(MainButton()).accessibilityLabel("Done editing").padding(.horizontal, 16).padding(.vertical, 10)
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
        .sheet(item: $fixing) { FixEntry(book: book, entry: $0).environment(\.theme, theme) }
        .sheet(item: $fixingTimes) { FixTimes(book: book, time: $0).environment(\.theme, theme) }
        .sheet(isPresented: $adds) { PickSheet(book: book, loop: loop, isLate: true).environment(\.theme, theme) }
        .sheet(isPresented: $addsNote) { NoteSheet(book: book, loop: loop).environment(\.theme, theme) }
    }

    private func detail(_ time: LoopTimes) -> String {
        let isLast = time.loop == book.log.currentLoop - 1
        let rest = isLast && book.breakNow(at: .now) != nil ? "on break now" : time.rest.map { "break \(clockText($0))" } ?? (book.hasEnded && isLast ? nil : "break not recorded")
        return ["In at \(time.cameIn.raceText(book.race, time: true))", rest].compactMap { $0 }.joined(separator: ", ")
    }

    private func amount(_ name: String, _ value: String) -> some View {
        HStack { Text(name).font(.yard(16)); Spacer(); Text(value).font(.yard(16, bold: true)) }.accessibilityElement(children: .combine)
    }
}

struct FixEntry: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    let entry: Entry
    @State private var amount: Double?

    init(book: RaceBook, entry: Entry) {
        self.book = book; self.entry = entry
        _amount = State(initialValue: entry.amount)
    }

    /// Water is kept in ounces. Everything else is in servings.
    private var isWater: Bool { entry.foodID == Food.water.id }
    private var ounces: Binding<Double?> {
        let unit = FluidUnit.current
        return Binding { amount.map { (unit.shown($0 * FluidUnit.millilitersPerOunce) * 100).rounded() / 100 } } set: { amount = $0.map { unit.milliliters($0) / FluidUnit.millilitersPerOunce } }
    }
    private var isValid: Bool { amount.map { $0 > 0 && $0 <= (isWater ? 500 : 100) } ?? false }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("Fix this entry").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Text("\(book.race.tracking.section.capitalized) \(entry.loop), \(entry.loggedAt.raceText(book.race, time: true))")
                    .font(.yard(13)).foregroundStyle(Color(theme.mutedInk))
                Text(book.foods[entry.foodID]?.name ?? "").font(.yard(16, bold: true))
                Text("How much was finished?").font(.yard(16, bold: true))
                Segments(options: [("A quarter", entry.amount / 4), ("Half", entry.amount / 2), ("All", entry.amount)],
                         selection: Binding { amount ?? 0 } set: { amount = $0 })
                if isWater {
                    StepField(label: FluidUnit.current == .ounces ? "Ounces" : "Milliliters", step: FluidUnit.current == .ounces ? 1 : 50, least: 1, value: ounces)
                } else {
                    StepField(label: "Servings", step: 0.5, least: 0.25, value: $amount)
                }
                Button("Save") {
                    if let amount { model.correct(entry, to: amount, in: book) }
                    dismiss()
                }
                .buttonStyle(MainButton()).disabled(!isValid)
                Button("Delete entry") { model.deleteEntry(entry, in: book); dismiss() }.buttonStyle(SecondButton())
                Button("Cancel") { dismiss() }.font(.yard(16, bold: true)).frame(minHeight: 44)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
        .presentationDetents([.large])
    }
}

/// Loop by loop, or one nutrient across the race.
struct LogContent: View {
    let book: RaceBook
    let now: Date
    private enum Part { case loops, chart }
    @State private var part = Part.loops

    var body: some View {
        Segments(options: [("\(book.race.tracking.section.capitalized)s", .loops), ("Chart", .chart)], selection: $part)
        switch part {
        case .loops: LoopCards(book: book, now: now)
        case .chart:
            LoopChart(book: book, now: now)
            AverageTimes(book: book, now: now)
        }
    }
}
