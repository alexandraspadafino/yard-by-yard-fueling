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
                Text(book.hasEnded ? "Fix the finish" : "End the race?").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                if let n = book.loopsFinished {
                    let section = book.race.tracking.section
                    Text("The athlete has come in from \(n) \(section)\(n == 1 ? "" : "s"). If they just finished one, go back and tap Athlete is in first.").font(.yard(16))
                }
                Text("You can still fix entries after.").font(.yard(16))
                Field(label: "Finish time") { DatePicker("Finish time", selection: $time, in: book.race.start...Date.now).labelsHidden() }
                    .environment(\.timeZone, book.race.timeZone)
                NumberField(label: "Distance covered, \(unitName(book.race.unit))", prompt: "Optional", value: $distance)
                if let problem { Text(problem).font(.yard(13, bold: true)) }
                Button(book.hasEnded ? "Save" : "End race") {
                    // Read again here, so a race ended right now isn't refused as being in the future.
                    if model.end(book, at: min(time, .now), meters: distance.map { $0 * book.race.unit.meters }) { dismiss() } else {
                        problem = "The finish has to be after the start and the last time the athlete came in."
                    }
                }
                .buttonStyle(MainButton()).disabled(distance.map { $0 > 10_000 } ?? false)
                Button(book.hasEnded ? "Cancel" : "Keep going") { dismiss() }.buttonStyle(SecondButton())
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
    @State private var showsMore = false

    private var section: String { book.race.tracking.section }

    var body: some View {
        RacePage(title: model.athleteName(in: book).map { "Well done, \($0)!" } ?? "Well done!") {
            Button("Fix the finish", systemImage: "pencil") { fixesEnd = true }
            if !model.hasRaceGoing { Button("The race isn't over", systemImage: "arrow.uturn.backward") { model.reopen(book) } }
            Button("Delete this race", systemImage: "trash", role: .destructive) { confirmsDelete = true }
        } content: {
            Text(book.race.name).font(.yard(16, bold: true))
            Card {
                HStack(alignment: .top) {
                    if let n = book.loopsFinished { big("\(n)", n == 1 ? section : "\(section)s") }
                    big(book.race.finishedMeters.map { distanceText($0, book.race.unit) } ?? "–", unitName(book.race.unit))
                    big(Duration.seconds(book.duration(at: .now)).formatted(.time(pattern: .hourMinuteSecond)), "time")
                }
                .padding(.vertical, 12)
            }
            if let goals = book.carbGoalsMet(at: .now) {
                Text("Carb goal met on \(goals.met) of \(goals.of) \(section)\(goals.of == 1 ? "" : "s")").font(.yard(16, bold: true))
            }
            totals
            LogContent(book: book, now: .now)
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
            Text(value).font(.yard(26, bold: true, as: .title)).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }

    private var totals: some View {
        let total = book.raceTotal(), hourly = book.perHour(at: .now), powder = book.raceBottleCarbs()
        func show(_ n: Nutrient, _ from: Nutrients) -> String {
            n.text(from[n], mayBeMore: total.missing.contains(n))
        }
        let main: [Nutrient] = [.carbs, .sodium, .caffeine, .fluids], shown = main + (showsMore ? Nutrient.formOrder.filter { !main.contains($0) } : [])
        return Card {
            Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 11) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    Text("Total")
                    Text("Per hour")
                }
                .font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                ForEach(shown, id: \.self) { n in
                    GridRow {
                        Text(n.title).font(.yard(16, bold: true)).frame(maxWidth: .infinity, alignment: .leading)
                        Text(show(n, total.nutrients)).font(.yard(16))
                        Text(hourly.flatMap { $0[n] == 0 && total.missing.contains(n) ? nil : show(n, $0) } ?? "–").font(.yard(16))
                    }
                    if n == .carbs, powder > 0 {
                        GridRow {
                            Text("Carbs in the bottle").font(.yard(16, bold: true)).frame(maxWidth: .infinity, alignment: .leading)
                            Text(n.text(powder, mayBeMore: false)).font(.yard(16))
                            Text(hourly == nil ? "–" : n.text(powder * 3600 / book.duration(at: .now), mayBeMore: false)).font(.yard(16))
                        }
                    }
                }
            }
            .padding(.top, 12)
            Button(showsMore ? "Less" : "More") { showsMore.toggle() }.font(.yard(16, bold: true)).frame(maxWidth: .infinity, minHeight: 46, alignment: .leading).contentShape(.rect)
                .accessibilityLabel(showsMore ? "Fewer totals" : "More totals")
            if shown.contains(where: { total.missing.contains($0) && total.nutrients[$0] > 0 }) {
                Text("+ means a food's label didn't list it, so there may be more.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 10)
            }
        }
    }
}

struct RacesPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let books = model.finishedBooks
        SetupPage(title: "My races") {
            Card {
                ForEach(books) { book in
                    if book.id != books.first?.id { RowLine() }
                    PlanRow(title: book.race.name, detail: detail(book)) { model.openSummary(book) }
                }
            }
        } footer: {
            // One race at a time. The one going is on Home.
            if !model.hasRaceGoing { Button(model.draft == nil ? "New race" : "Continue setting up") { model.newRace() }.buttonStyle(MainButton()) }
            #if DEBUG
            // Debug builds only. Makes a finished race with made-up records, for checking the summary and Analytics.
            Button("Create test race") { model.createTestRace() }.buttonStyle(SecondButton())
            #endif
        }
    }

    private func detail(_ book: RaceBook) -> String {
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.timeZone = book.race.timeZone
        let section = book.race.tracking.section
        return book.race.start.formatted(style) + "\n" + [book.loopsFinished.map { "\($0) \(section)\($0 == 1 ? "" : "s")" },
                book.race.finishedMeters.map { "\(distanceText($0, book.race.unit)) \(unitName(book.race.unit))" }, clockText(book.duration(at: .now))]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// The reminder, the colors, and ending the race.
struct SettingsPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    @State private var ends = false

    var body: some View {
        TabPage(title: "Settings") {
            Text("Remind me if nothing is logged for").font(.yard(16, bold: true)).padding(.top, 6)
            Segments(options: reminderChoices, selection: Binding { book.race.reminderAfter } set: { model.setReminder($0, in: book) })
            if book.race.reminderAfter != nil { BlockedNote() }
            Text("Colors").font(.yard(16, bold: true)).padding(.top, 10)
            Segments(options: [("Follow the sun", ColorChoice.sun), ("Always day", .day), ("Always night", .night)], selection: Bindable(model).colors)
            if book.race.actualStart != nil {
                RowLine().padding(.top, 48)
                Button("End race") { ends = true }.buttonStyle(SecondButton()).padding(.top, 12)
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
        let foods = Binding { model.foods(of: book) } set: { model.setFoods($0, of: book) }, allergies = model.allergies(in: book)
        if page == nil {
            TabPage(title: "Foods and drinks") { FoodList(foods: foods, allergies: allergies) { page = $0 } }
        } else {
            FoodFlow(foods: foods, page: $page, allergies: allergies, past: []) { id in foods.wrappedValue.removeAll { $0.id == id } }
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
                Text(title).font(.yard(26, bold: true, as: .title)).accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 14)
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
    }
}
