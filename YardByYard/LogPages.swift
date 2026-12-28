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
                    let isOn = n == nutrient
                    Button { nutrient = n } label: {
                        Text(n.title).font(.yard(13.5, bold: true)).padding(.horizontal, 14).frame(minHeight: 44)
                            .foregroundStyle(Color(isOn ? theme.onButton : theme.ink))
                            .background(Color(isOn ? theme.button : theme.background), in: .capsule)
                            .overlay(Capsule().strokeBorder(Color(isOn ? theme.button : theme.ink), lineWidth: 1.5))
                    }
                    .buttonStyle(StillButton()).accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(nutrient.title) per \(section)\(nutrient.unit.isEmpty ? "" : ", \(nutrient.unit)")").font(.yard(16, bold: true))
                if rows.contains(where: { $0.goal != nil }) { note("The line marks the goal.") }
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

/// Everything logged, newest loop first. Tap an entry to fix it.
struct EntryList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var fixing: Entry?
    @State private var addingTo: LoopNumber?

    struct LoopNumber: Identifiable { let id: Int }
    private var section: String { book.race.tracking.section }

    var body: some View {
        ForEach((1...book.lastLoop(at: now)).reversed(), id: \.self) { loop in
            HStack {
                Text("\(section.capitalized) \(loop)").font(.yard(16, bold: true)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Add") { addingTo = LoopNumber(id: loop) }.font(.yard(14.5, bold: true)).frame(minWidth: 60, minHeight: 44, alignment: .trailing)
                    .accessibilityLabel("Add to \(section) \(loop)")
            }
            let entries = book.log.entries(inLoop: loop), notes = book.log.notes(inLoop: loop)
            if entries.isEmpty, notes.isEmpty {
                Text("Nothing logged").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            } else {
                Card {
                    ForEach(entries) { entry in
                        if entry.id != entries.first?.id { RowLine() }
                        PlanRow(title: book.names([entry.foodID: entry.amount]),
                                detail: "\(entry.loggedAt.raceText(book.race, time: true)), logged by \(entry.loggedBy)") { fixing = entry }
                    }
                    ForEach(notes) { note in
                        if !entries.isEmpty || note.id != notes.first?.id { RowLine() }
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text((note.feelings.map(\.rawValue) + (note.text.isEmpty ? [] : [note.text])).joined(separator: ". ")).font(.yard(14.5))
                                Text("Note, \(note.at.raceText(book.race, time: true))").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                            }
                            Spacer()
                            Button("Remove") { model.removeNote(note.id, in: book) }.font(.yard(14, bold: true)).frame(minHeight: 44).accessibilityLabel("Remove note")
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
        }
        .sheet(item: $fixing) { FixEntry(book: book, entry: $0).environment(\.theme, theme) }
        .sheet(item: $addingTo) { PickSheet(book: book, loop: $0.id, isLate: true).environment(\.theme, theme) }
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

    private var isValid: Bool { amount.map { $0 > 0 && $0 <= 100 } ?? false }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("Fix this entry").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Text("\(book.race.tracking.section.capitalized) \(entry.loop), \(entry.loggedAt.raceText(book.race, time: true)), logged by \(entry.loggedBy)")
                    .font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
                Text(book.foods[entry.foodID]?.name ?? "").font(.yard(18, bold: true))
                Text("How much was finished?").font(.yard(14.5, bold: true))
                Segments(options: [("A quarter", entry.amount / 4), ("Half", entry.amount / 2), ("All", entry.amount)],
                         selection: Binding { amount ?? 0 } set: { amount = $0 })
                StepField(label: "Servings", step: 0.5, least: 0.25, value: $amount)
                Button("Save") {
                    if let amount { model.correct(entry, to: amount, in: book) }
                    dismiss()
                }
                .buttonStyle(MainButton()).disabled(!isValid)
                Button("Delete entry") { model.deleteEntry(entry, in: book); dismiss() }.buttonStyle(OutlineButton())
                Button("Cancel") { dismiss() }.font(.yard(15, bold: true)).frame(minHeight: 44)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
        .presentationDetents([.large])
    }
}

/// Switches between the chart, the entries and the times, so a long race never means scrolling past one to reach the other.
struct LogContent: View {
    let book: RaceBook
    let now: Date
    private enum Part { case chart, entries, times }
    @State private var part = Part.chart

    var body: some View {
        // Without "Athlete is in", there are no loop or break times to show.
        Segments(options: [("Chart", .chart), ("Entries", .entries)] + (book.race.advancesByClock ? [] : [("Times", .times)]), selection: $part)
        switch part {
        case .chart: LoopChart(book: book, now: now)
        case .entries: EntryList(book: book, now: now)
        case .times: TimesList(book: book, now: now)
        }
    }
}
