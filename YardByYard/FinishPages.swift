import SwiftUI
import YardCore

private func distanceText(_ meters: Double, _ unit: DistanceUnit) -> String {
    (meters / unit.meters).formatted(.number.precision(.fractionLength(0...1)))
}
private func unitName(_ unit: DistanceUnit) -> String { unit == .miles ? "miles" : "km" }

/// Asks first, so nobody ends the race by accident.
struct EndRaceSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    @State private var time: Date
    @State private var distance: Double?
    @State private var problem: String?

    init(book: RaceBook) {
        self.book = book
        _time = State(initialValue: book.race.endedAt ?? .now)
        _distance = State(initialValue: (book.race.finishedMeters ?? book.expectedMeters).map { ($0 / book.race.unit.meters * 100).rounded() / 100 })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(book.hasEnded ? "Fix the finish" : "End the race?").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                if let n = book.loopsFinished {
                    let section = book.race.tracking.section
                    Text("The athlete has come in from \(n) \(section)\(n == 1 ? "" : "s"). If they just finished one, go back and tap Athlete is in first.").font(.yard(14.5))
                }
                Text("You can still fix entries after.").font(.yard(14.5))
                Field(label: "Finish time") { DatePicker("Finish time", selection: $time, in: book.race.start...Date.now).labelsHidden() }
                    .environment(\.timeZone, book.race.timeZone)
                NumberField(label: "Distance covered, \(unitName(book.race.unit))", prompt: "Optional", value: $distance)
                if let problem { Text(problem).font(.yard(13.5, bold: true)) }
                Button(book.hasEnded ? "Save" : "End race") {
                    // Read again here, so a race ended right now isn't refused as being in the future.
                    if model.end(book, at: min(time, .now), meters: distance.map { $0 * book.race.unit.meters }) { dismiss() } else {
                        problem = "The finish has to be after the start and the last time the athlete came in."
                    }
                }
                .buttonStyle(MainButton()).disabled(distance.map { $0 > 10_000 } ?? false)
                Button(book.hasEnded ? "Cancel" : "Keep going") { dismiss() }.buttonStyle(OutlineButton())
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}

struct SummaryPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    @State private var fixesEnd = false
    @State private var confirmsDelete = false

    private var title: String {
        guard let n = book.loopsFinished else { return "Finished" }
        return "\(n) \(book.race.tracking.section)\(n == 1 ? "" : "s")"
    }

    var body: some View {
        RacePage(title: title) {
            Text(book.race.name).font(.yard(18, bold: true))
            Card {
                HStack {
                    big(book.race.finishedMeters.map { distanceText($0, book.race.unit) } ?? "–", unitName(book.race.unit))
                    big(Duration.seconds(book.duration(at: .now)).formatted(.time(pattern: .hourMinuteSecond)), "hours:min:sec")
                }
                .padding(.vertical, 10)
            }
            totals
            LogContent(book: book, now: .now)
            Button("Fix finish time or distance") { fixesEnd = true }.buttonStyle(OutlineButton())
            if !model.hasRaceGoing { Button("The race isn't over") { model.reopen(book) }.buttonStyle(OutlineButton()) }
            Button("Delete this race") { confirmsDelete = true }
                .font(.yard(14, bold: true)).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Color(theme.mutedInk))
        } footer: {
            Button("Done") { model.closeSummary() }.buttonStyle(MainButton())
        }
        .sheet(isPresented: $fixesEnd) { EndRaceSheet(book: book).environment(\.theme, theme) }
        .alert("Delete \(book.race.name)?", isPresented: $confirmsDelete) {
            Button("Delete", role: .destructive) { model.delete(book) }
            Button("Keep it", role: .cancel) {}
        } message: { Text("This deletes the race and everything logged in it from this phone. It can't be undone.") }
    }

    private func big(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.yard(26, bold: true, as: .title))
            Text(label).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }

    private var totals: some View {
        let total = book.raceTotal(), hourly = book.perHour(at: .now)
        func show(_ n: Nutrient, _ from: Nutrients) -> String {
            n.text(from[n], mayBeMore: total.missing.contains(n))
        }
        return Card {
            Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 11) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    Text("Total")
                    Text("Per hour")
                }
                .font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                ForEach(Nutrient.formOrder, id: \.self) { n in
                    GridRow {
                        Text(n.title).font(.yard(13, bold: true)).frame(maxWidth: .infinity, alignment: .leading)
                        Text(show(n, total.nutrients)).font(.yard(13))
                        Text(hourly.flatMap { $0[n] == 0 && total.missing.contains(n) ? nil : show(n, $0) } ?? "–").font(.yard(13))
                    }
                }
            }
            .padding(.vertical, 10)
            if total.missing.contains(where: { total.nutrients[$0] > 0 }) {
                Text("+ means a food's label didn't list it, so there may be more.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 10)
            }
        }
    }
}

struct RacesPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let books = model.books.sorted { $0.race.start > $1.race.start }
        SetupPage(title: "My races") {
            Card {
                ForEach(books) { book in
                    if book.id != books.first?.id { RowLine() }
                    PlanRow(title: book.race.name, detail: detail(book)) { model.openSummary(book) }
                }
            }
        } footer: {
            Button("New race") { model.startSetup() }.buttonStyle(MainButton())
        }
    }

    private func detail(_ book: RaceBook) -> String {
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.timeZone = book.race.timeZone
        return [book.race.start.formatted(style), book.race.finishedMeters.map { "\(distanceText($0, book.race.unit)) \(unitName(book.race.unit))" }]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// Who is helping, the reminder, the colors, and ending the race.
struct CrewPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    @State private var ends = false

    var body: some View {
        TabPage(title: "Crew") {
            Card {
                Text("Crew sharing isn't ready yet. Everything is saved on this phone, and it works with no signal.")
                    .font(.yard(14.5)).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
            }
            if !book.hasEnded {
                Text("Remind me if nothing is logged for").font(.yard(16, bold: true)).padding(.top, 6)
                Segments(options: [("Off", nil), ("45 min", 2700), ("1 hour", 3600), ("2 hours", 7200)] as [(String, TimeInterval?)],
                         selection: Binding { book.race.reminderAfter } set: { model.setReminder($0, in: book) })
                if book.race.reminderAfter != nil { BlockedNote() }
            }
            Text("Colors").font(.yard(16, bold: true)).padding(.top, 6)
            Segments(options: [("Follow the sun", ColorChoice.sun), ("Always day", .day), ("Always night", .night)], selection: Bindable(model).colors)
            if book.race.actualStart != nil {
                Button("End race") { ends = true }.buttonStyle(OutlineButton()).padding(.top, 24)
            }
        }
        .sheet(isPresented: $ends) { EndRaceSheet(book: book).environment(\.theme, theme) }
    }
}

/// Foods during the race: add one, fix one, or fill in nutrition for something typed in a hurry.
struct FoodsTab: View {
    @Environment(AppModel.self) private var model
    let book: RaceBook
    /// Hides the tabs while a food is open.
    @Binding var page: FoodPage?

    var body: some View {
        let foods = Binding { model.foods(of: book) } set: { model.setFoods($0, of: book) }
        switch page {
        case nil: TabPage(title: "Foods and drinks") { FoodList(foods: foods) { page = $0 } }
        case .add(let kind): AddFoodPage(kind: kind, back: { page = nil }, open: { page = $0 })
        case .barcode(let kind): BarcodePage(kind: kind, back: { page = .add(kind) }, open: { page = $0 })
        case .photo(let kind): AddFoodPage(kind: kind, back: { page = .add(kind) }, open: { page = $0 }, startsWithPhoto: true)
        case .check(let food, let isNew, let note, let status):
            FoodForm(food: food, isNew: isNew, note: note, status: status, back: { page = isNew ? .add() : nil }) { saved in
                foods.wrappedValue = isNew ? foods.wrappedValue + [saved] : foods.wrappedValue.map { $0.id == saved.id ? saved : $0 }
                page = nil
            } delete: {
                foods.wrappedValue.removeAll { $0.id == food.id }
                page = nil
            }
        }
    }
}

/// A plain page with a large title, used by the tabs.
struct TabPage<Content: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.yard(27, bold: true, as: .title)).accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18).padding(.vertical, 14)
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
    }
}
