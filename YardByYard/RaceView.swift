import SwiftUI
import YardCore

enum ColorChoice: String, Codable { case sun, day, night }

/// Race day. The colors follow the sun at the race's town, unless the crew picks one look.
struct RaceView: View {
    enum Tab: String, CaseIterable { case race = "Race", foods = "Foods", log = "Log", analytics = "Analytics", settings = "Settings" }
    @Environment(AppModel.self) private var model
    let book: RaceBook
    @State private var tab = Tab.race
    @State private var foodPage: FoodPage?

    var body: some View {
        // In step with the start, so a backyard loop changes over exactly on the hour.
        TimelineView(.periodic(from: book.race.start.addingTimeInterval((Date.now.timeIntervalSince(book.race.start) / 30).rounded(.down) * 30), by: 30)) { time in
            let theme = Theme(model.sky(at: time.date)), stop = book.hasEnded ? nil : model.openStop(book)
            VStack(spacing: 0) {
                if book.hasEnded {
                    // A finished race keeps the summary, the log and Analytics. Analytics opens first, right after End race.
                    switch tab {
                    case .analytics: AnalyticsTab(book: book)
                    case .log: TabPage(title: "Log") { LogContent(book: book, now: time.date) }
                    default: SummaryPage(book: book)
                    }
                    TabBar(tab: $tab, foodsNeedWork: false, tabs: [.race, .analytics, .log])
                } else if let stop {
                    StopPage(book: book, loop: stop, now: time.date).id(stop)
                } else {
                    switch tab {
                    case .race:
                        if book.race.actualStart == nil { StartPage(book: book, now: time.date) } else { UnderWayPage(book: book, now: time.date) }
                    case .foods: FoodsTab(book: book, page: $foodPage)
                    case .log: TabPage(title: "Log") {
                        if book.race.actualStart == nil { Text("Everything you log will show up here once the race starts.").font(.yard(16)) } else { LogContent(book: book, now: time.date) }
                    }
                    case .analytics: AnalyticsTab(book: book)
                    case .settings: SettingsPage(book: book)
                    }
                    if foodPage == nil || tab != .foods { TabBar(tab: $tab, foodsNeedWork: model.foods(of: book).contains(where: \.needsNutrition)) }
                }
            }
            .environment(\.theme, theme)
            // Only before the start, so nobody leaves a race by accident.
            .environment(\.goHome, book.race.actualStart == nil ? { model.goHome() } : nil)
            .preferredColorScheme(theme.isDark ? .dark : .light)
        }
        // Ending the race goes straight to the connect prompt on Analytics.
        .onChange(of: book.hasEnded) { _, ended in if ended { tab = .analytics } }
    }
}

private struct TabBar: View {
    @Environment(\.theme) private var theme
    @Binding var tab: RaceView.Tab
    /// Puts a dot on Foods, for something typed in a hurry that has no nutrition yet.
    let foodsNeedWork: Bool
    /// The tabs shown. A finished race leaves out Foods and Settings.
    var tabs: [RaceView.Tab] = RaceView.Tab.allCases
    private let icons: [RaceView.Tab: String] = [.race: "figure.run", .foods: "fork.knife", .log: "list.bullet", .analytics: "chart.bar.xaxis", .settings: "gearshape"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { t in
                let isOn = t == tab, hasDot = t == .foods && foodsNeedWork
                Button { tab = t } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icons[t] ?? "circle").font(.system(size: 18, weight: .semibold)).frame(height: 22)
                            .overlay(alignment: .topTrailing) { if hasDot { Circle().fill(Color(theme.accent)).frame(width: 9, height: 9).offset(x: 9, y: -1) } }
                        Text(t.rawValue).font(.yard(13, bold: isOn, as: .caption))
                        Capsule().fill(isOn ? Color(theme.accent) : .clear).frame(width: 28, height: 3)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(StillButton())
                .foregroundStyle(Color(isOn ? theme.cardInk : theme.cardMutedInk))
                .accessibilityLabel("\(t.rawValue) tab\(hasDot ? ", some foods need nutrition" : "")").accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.top, 4)
        .background(Color(theme.card).ignoresSafeArea(edges: .bottom))
    }
}

/// Rolling hills with the sun, or at night the stars and a headlamp.
struct RaceHero: View {
    @Environment(\.theme) private var theme
    let title: String
    /// Room kept clear on the right, for the buttons on top of the picture.
    var clear: CGFloat = 18
    /// Room kept clear on the left, for a back arrow.
    var leading: CGFloat = 16
    var height: CGFloat = 104

    var body: some View {
        GeometryReader { screen in
            let top = screen.safeAreaInsets.top
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    var c = context
                    let s = size.width / 390, h: CGFloat = 170, sky = size.height / s
                    c.scaleBy(x: s, y: s)
                    c.fill(Path(CGRect(x: 0, y: 0, width: 390, height: sky)),
                           with: .linearGradient(Gradient(colors: [Color(theme.skyTop), Color(theme.skyBottom)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: sky)))
                    c.translateBy(x: 0, y: sky - h)
                    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y * 0.62 + 12) }
                    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
                        let p = pt(x, y)
                        c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
                    }
                    dot(250, 62 + 118 * (1 - theme.sunHeight), 26, Color(theme.sun))
                    for (x, y) in [(222, 24), (268, 68), (300, 20), (352, 86), (210, 74), (372, 46)] as [(CGFloat, CGFloat)] {
                        dot(x, y, 2, Color(theme.ink).opacity(theme.darkness))
                    }
                    func hill(_ curves: [(CGPoint, CGPoint, CGPoint)], from: CGPoint, _ color: Color) {
                        var p = Path()
                        p.move(to: from)
                        for (to, a, b) in curves { p.addCurve(to: to, control1: a, control2: b) }
                        p.addLine(to: CGPoint(x: 390, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
                        c.fill(p, with: .color(color))
                    }
                    hill([(pt(130, 150), pt(50, 120), pt(90, 118)), (pt(262, 112), pt(170, 182), pt(210, 92)), (pt(390, 104), pt(314, 132), pt(340, 150))], from: pt(0, 176), Color(theme.farHill))
                    hill([(pt(176, 184), pt(60, 172), pt(120, 196)), (pt(390, 188), pt(232, 172), pt(300, 150))], from: pt(0, 214), Color(theme.nearHill))
                    var beam = Path()
                    beam.move(to: pt(92, 186)); beam.addLine(to: pt(318, 150))
                    beam.addCurve(to: pt(318, 214), control1: pt(350, 170), control2: pt(350, 204)); beam.closeSubpath()
                    let lamp = Color(RGB(0xcdb5ff))
                    c.fill(beam, with: .linearGradient(Gradient(colors: [lamp.opacity(0.75 * theme.darkness), lamp.opacity(0)]), startPoint: pt(92, 186), endPoint: pt(340, 180)))
                    dot(92, 186, 5, Color(RGB(0xe2d3ff)).opacity(theme.darkness))
                    hill([(pt(390, 222), pt(90, 222), pt(210, 236))], from: pt(0, 240), Color(theme.background))
                }
                .accessibilityHidden(true)
                Text(title).font(.yard(26, bold: true, as: .largeTitle)).foregroundStyle(Color(theme.skyInk))
                    .minimumScaleFactor(0.6).lineLimit(2).padding(.leading, leading).padding(.trailing, clear).padding(.top, top + 12)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(height: height + top).offset(y: -top)
        }
        .frame(height: height)
    }
}

/// Hero on top, content below, main button always in reach.
/// Its parts are boxed in AnyView on purpose. A phone's main thread has only 1 MB of stack, and this page is
/// built once for every size that's tried, which is too much when the parts are stored inside each other.
struct RacePage: View {
    @Environment(\.theme) private var theme
    @Environment(\.goHome) private var goHome
    private let title: String
    /// Packs the content closer, step by step, until it all shows without scrolling. The Race tab uses this.
    private let fits: Bool
    /// When set, a back arrow sits at the top left.
    private let back: (() -> Void)?
    private let menu: AnyView?
    /// Optional button at the top right, next to Home, such as a check-in.
    private let corner: AnyView?
    private let content: AnyView
    private let footer: AnyView

    init<Menu: View, Content: View, Footer: View>(title: String, fits: Bool = false, back: (() -> Void)? = nil, corner: AnyView? = nil, @ViewBuilder menu: () -> Menu, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.title = title; self.fits = fits; self.back = back; self.corner = corner
        self.menu = Menu.self == EmptyView.self ? nil : AnyView(MoreMenu(items: menu))
        self.content = AnyView(content()); self.footer = AnyView(footer())
    }

    var body: some View {
        GeometryReader { space in
            VStack(spacing: 0) {
                // A lower picture on the smallest phones, where every line counts.
                hero(fits && space.size.height < 640 ? 72 : 104)
                middle
                VStack(spacing: 8) { footer }.padding(.horizontal, 16).padding(.vertical, 10)
            }
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
    }

    private func hero(_ height: CGFloat) -> some View {
        RaceHero(title: title, clear: (goHome != nil ? 136 : menu != nil ? 82 : 18) + (corner != nil ? 96 : 0), leading: back == nil ? 16 : 80, height: height).overlay(alignment: .topTrailing) {
            HStack(spacing: 8) {
                corner
                HomeButton()
                menu
            }
            .padding(.trailing, 16).padding(.top, 14)
        }
        .overlay(alignment: .topLeading) {
            if let back {
                Button(action: back) {
                    Pill { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)) }
                }
                .buttonStyle(.plain).accessibilityLabel("Back")
                .padding(.leading, 16).padding(.top, 14)
            }
        }
    }

    @ViewBuilder private var middle: some View {
        if fits {
            ViewThatFits(in: .vertical) {
                ForEach(0..<5) { AnyView(column($0)) }
                // Only for the very largest text sizes, where cutting something off would be worse.
                AnyView(ScrollView { column(4) })
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            ScrollView { column(0) }.scrollBounceBehavior(.basedOnSize)
        }
    }

    private func column(_ tightness: Int) -> some View {
        VStack(alignment: .leading, spacing: [12, 10, 8, 6, 5][tightness]) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, [10, 6, 4, 2, 0][tightness])
            .environment(\.tightness, tightness)
    }
}

/// What the plan calls for in one loop.
struct LoopPlan: View {
    @Environment(\.theme) private var theme
    @Environment(\.tightness) private var tightness
    let book: RaceBook
    let loop: Int

    private var section: String { book.race.tracking.section }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 0) {
                if let goal = book.plan.goal(forLoop: loop) { line("Goals", goal.text) }
                ForEach(Array(book.due(inLoop: loop).enumerated()), id: \.offset) { _, item in
                    RowLine()
                    line(book.foods[item.foodID]?.name ?? "", detail(item))
                }
                if let bottle = book.plan.bottle {
                    RowLine()
                    line("Water", "\(book.names([Food.water.id: bottle / FluidUnit.millilitersPerOunce])), in the bottle")
                }
                if book.hasUnplacedItems(inLoop: loop) {
                    RowLine()
                    Text("Items set by the hour or clock show up here once \(section) \(loop) begins.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)).padding(.vertical, 9)
                }
            }
        }
    }

    private func detail(_ item: DueItem) -> String {
        (item.servings.map(servingsText) ?? "Amount not listed") + (item.isCaffeine ? ", caffeine" : book.foods[item.foodID]?.goesInBottle == true ? ", in the bottle" : item.place == .carried ? ", carried" : ", at the stop")
    }

    private func line(_ title: String, _ detail: String) -> some View {
        let layout = tightness > 1 ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
        return layout {
            Text(title).font(.yard(tightness > 2 ? 13 : 16, bold: true))
            Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, [9, 6, 5, 3, 1][tightness])
        .accessibilityElement(children: .combine)
    }
}

struct StartPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var confirmsStart = false
    @State private var confirmsDelete = false

    private var wait: TimeInterval { book.race.scheduledStart.timeIntervalSince(now) }

    var body: some View {
        RacePage(title: book.race.name, fits: true) {
            Button("Delete this race", systemImage: "trash", role: .destructive) { confirmsDelete = true }
        } content: {
            Card {
                VStack(alignment: .leading, spacing: 3) {
                    countdown.font(.yard(26, bold: true, as: .title)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    Text(book.race.scheduledStart.raceText(book.race)).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
            Text("Fueling starts with \(book.race.tracking.section) 2").font(.yard(16, bold: true)).padding(.top, 4)
            LoopPlan(book: book, loop: 2)
            Button("See or change the plan") { model.changePlan(of: book) }.buttonStyle(SecondButton())
            if book.race.reminderAfter != nil { BlockedNote() }
        } footer: {
            // Quiet until the last hour, so looking around doesn't start a race that's days away.
            if wait > 3600 {
                Button("Start race") { confirmsStart = true }.buttonStyle(SecondButton())
            } else {
                Button("Start race", action: start).buttonStyle(MainButton())
                Text("Started already? You can fix the start time after.").font(.yard(13)).foregroundStyle(Color(theme.mutedInk))
            }
        }
        .alert("Start the race now?", isPresented: $confirmsStart) {
            Button("Start now", action: start)
            Button("Not yet", role: .cancel) {}
        } message: { Text("It's planned for \(book.race.scheduledStart.raceText(book.race)).") }
        .alert("Delete \(book.race.name)?", isPresented: $confirmsDelete) {
            Button("Delete", role: .destructive) { model.delete(book) }
            Button("Keep it", role: .cancel) {}
        } message: { Text("This deletes the race, its plan and its foods from this phone. It can't be undone.") }
    }

    private var countdown: Text {
        if wait <= 0 { return Text("Ready to start") }
        if wait < 86400 { return Text("Starts in ") + Text(timerInterval: min(.now, book.race.scheduledStart)...book.race.scheduledStart, countsDown: true) }
        let hours = Int(wait / 3600), days = hours / 24, left = hours % 24
        return Text("Starts in \(days) day\(days == 1 ? "" : "s")\(left == 0 ? "" : ", \(left) hour\(left == 1 ? "" : "s")")")
    }

    private func start() {
        model.change(book) { $0.start(at: .now) }
        if book.race.reminderAfter != nil || book.clockStartsLoops { Task { await model.reminders.ask() } }
    }
}

/// The main race screen, while the athlete is out: the goals, the clock, what to have ready and one big button.
struct UnderWayPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var fixesStart = false
    @State private var changesGoals = false
    /// Kept here, so every version of the card that's tried for size has it.
    @State private var idea: Suggestion?

    private struct Need: Equatable { let book: RaceBook; let loop: Int }
    /// The loop the crew is getting food ready for.
    private var serving: Int {
        let loop = book.currentLoop(at: now)
        return (book.race.advancesByClock || book.breakNow(at: now) != nil) && loop > 1 ? loop : loop + 1
    }

    /// The countdown's section and its end. Backyard last man standing always uses the clock's hour, not when the runner came in.
    private var countdownEnd: (section: Int, end: Date)? {
        if book.clockStartsLoops, let length = book.race.fixedSection, length > 0 {
            let index = max(0, Int(now.timeIntervalSince(book.race.start) / length))
            return (index + 1, book.race.start.addingTimeInterval(Double(index + 1) * length))
        }
        let loop = book.currentLoop(at: now)
        return sectionEnd(loop).map { (loop, $0) }
    }

    /// When the current section ends. Only known where the clock starts each section; nil otherwise.
    private func sectionEnd(_ loop: Int) -> Date? {
        guard book.race.fixedSection != nil, let from = book.window(forLoop: loop + 1)?.lowerBound else { return nil }
        return book.race.start.addingTimeInterval(from)
    }

    var body: some View {
        let loop = book.currentLoop(at: now), section = book.race.tracking.section, byClock = book.race.advancesByClock
        let onBreak = book.breakNow(at: now) != nil, last = loop - 1
        RacePage(title: "\(section.capitalized) \(loop)", fits: true) {
            Button("Fix start time", systemImage: "clock") { fixesStart = true }
            Button("Change goals from \(section) \(loop + 1)", systemImage: "target") { changesGoals = true }
            Button("Change the plan", systemImage: "list.bullet.clipboard") { model.changePlan(of: book) }
        } content: {
            // The one time on this page: how long until the current section ends. Once the hour has passed
            // with the runner still out, it counts how far past instead of sticking at 0:00.
            if let countdown = countdownEnd {
                let end = countdown.end
                VStack(alignment: .leading, spacing: 2) {
                    if now < end {
                        Text(timerInterval: now...end, countsDown: true)
                            .font(.yard(44, bold: true, as: .largeTitle)).monospacedDigit()
                        Text("left in this \(section)").font(.yard(15, bold: true)).foregroundStyle(Color(theme.mutedInk))
                    } else {
                        Text(end, style: .timer)
                            .font(.yard(44, bold: true, as: .largeTitle)).monospacedDigit()
                        Text("past the hour. Tap Athlete is in when they come in.").font(.yard(15, bold: true)).foregroundStyle(Color(theme.mutedInk))
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if serving == loop {
                ReadyCard(book: book, loop: loop, idea: idea, title: "Still to have on \(section) \(loop)")
            } else {
                ReadyCard(book: book, loop: loop + 1, idea: idea, title: byClock ? "Up next, \(section) \(loop + 1)" : "Ready for when they come in")
            }
            if let next = book.nextCaffeine(after: now) {
                Text("Next caffeine: \(next.at.raceText(book.race, time: true)) · \(book.names([next.foodID: next.servings]))").font(.yard(16, bold: true))
            }
        } footer: {
            if byClock {
                Button("Log food") { model.openStop(book, loop: loop) }.buttonStyle(MainButton())
            } else if onBreak {
                // Ends the break and moves the card on to the next stop.
                Button("Athlete left the tent") { model.athleteIsOut(book, after: last) }.buttonStyle(MainButton())
                // For when nobody tapped it as they left. A backyard race is timed by the clock, so it never needs this.
                if !book.clockStartsLoops {
                    Button("Already back from \(section) \(loop)") { model.athleteIsIn(book, from: loop) }.font(.yard(16, bold: true)).frame(minHeight: 44)
                }
            } else {
                Button("Athlete is in") { model.athleteIsIn(book, from: loop) }.buttonStyle(MainButton())
                if let out = book.log.wentOut(after: last), !book.clockStartsLoops, now.timeIntervalSince(out) < 600 {
                    Button("Athlete isn't out yet") { model.undoDeparture(book, after: last) }.font(.yard(16, bold: true)).frame(minHeight: 44)
                }
            }
        }
        .task(id: Need(book: book, loop: serving)) {
            let book = book, loop = serving
            let found = await Task.detached { book.suggestions(forLoop: loop).first }.value
            if !Task.isCancelled { idea = found }
        }
        .sheet(isPresented: $fixesStart) { FixStart(book: book).environment(\.theme, theme).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $changesGoals) { GoalEditor(book: book, fromLoop: loop + 1).environment(\.theme, theme).presentationDetents([.medium, .large]) }
    }
}

extension [DueItem] {
    /// "Carry" when everything goes along, or both when something is taken at the stop.
    var carryTitle: String { allSatisfy { $0.place == .carried } ? "Carry" : "Carry or take" }
}

/// What the crew should have in hand for one loop: the first food suggestion, and apart from it, what the schedule calls for.
private struct ReadyCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.tightness) private var tightness
    let book: RaceBook
    let loop: Int
    let idea: Suggestion?
    let title: String

    var body: some View {
        let due = book.dueToCarry(inLoop: loop), needsFood = !book.hasLoggedFood(inLoop: loop), hasBottle = book.needsBottle(inLoop: loop) || !book.dueInBottle(inLoop: loop).isEmpty
        let taken = due.filter { $0.place == .atStop }, carried = due.filter { $0.place == .carried }
        let eats = needsFood ? idea?.lines(book) ?? [] : [], carries = hasBottle || !carried.isEmpty
        Card {
            VStack(alignment: .leading, spacing: [7, 5, 3, 3, 1][tightness]) {
                Text(title).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                // Side by side when there's little room, with "Take" in the shorter column.
                if tightness > 2 {
                    let bottleLines = hasBottle ? book.dueInBottle(inLoop: loop).count + 1 : 0, takesLeft = eats.count + taken.count <= carried.count + bottleLines
                    HStack(alignment: .top, spacing: 12) {
                        if !eats.isEmpty || (takesLeft && !taken.isEmpty) {
                            VStack(alignment: .leading, spacing: 3) { eat(eats); if takesLeft { take(taken) } }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if carries || (!takesLeft && !taken.isEmpty) { VStack(alignment: .leading, spacing: 3) { if !takesLeft { take(taken) }; if carries { carry(carried, hasBottle) } }.frame(maxWidth: .infinity, alignment: .leading) }
                    }
                } else {
                    eat(eats)
                    if !eats.isEmpty, !taken.isEmpty || carries { divider }
                    take(taken)
                    if !taken.isEmpty, carries { divider }
                    if carries { carry(carried, hasBottle) }
                }
                if due.isEmpty, !hasBottle, idea == nil || !needsFood { Text(needsFood ? "Nothing scheduled. Pick any food." : "Everything planned is logged.").font(.yard(16, bold: true)) }
                if book.hasUnplacedItems(inLoop: loop) {
                    Text("Items set by the hour or clock show up once they're in.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, [12, 8, 4, 2, 0][tightness])
            .accessibilityElement(children: .combine)
        }
    }

    private var divider: some View { RowLine().padding(.vertical, [5, 3, 2, 0, 0][tightness]) }
    /// A filled band across the card, the same size as the foods, so each section is easy to find.
    private func heading(_ text: String) -> some View {
        Text(text).font(.yard([26, 20, 16, 16, 13][tightness], bold: true)).minimumScaleFactor(0.7)
            .foregroundStyle(Color(theme.onAccent))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10).padding(.vertical, [6, 5, 4, 3, 2][tightness])
            .background(Color(theme.accent), in: .rect(cornerRadius: 8))
    }

    @ViewBuilder private func eat(_ lines: [String]) -> some View {
        if !lines.isEmpty {
            heading("Eat")
            ForEach(lines, id: \.self) { line($0, "fork.knife") }
        }
    }

    @ViewBuilder private func take(_ items: [DueItem]) -> some View {
        if !items.isEmpty {
            heading("Take before going out")
            list(items) { $0.isCaffeine ? "bolt.fill" : "pills.fill" }
        }
    }

    @ViewBuilder private func carry(_ items: [DueItem], _ hasBottle: Bool) -> some View {
        heading("To carry")
        if hasBottle {
            let mixed = book.dueInBottle(inLoop: loop)
            if book.needsBottle(inLoop: loop) { line(book.plan.bottle.map { book.names([Food.water.id: $0 / FluidUnit.millilitersPerOunce]) } ?? "Water", "drop.fill") }
            if !mixed.isEmpty {
                list(mixed) { _ in "plus" }
                Text("Mixed into the bottle").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)).padding(.leading, 30)
            }
        }
        list(items) { _ in "pills.fill" }
    }

    private func list(_ items: [DueItem], icon: @escaping (DueItem) -> String) -> some View {
        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
            line(item.servings.map { book.names([item.foodID: $0]) } ?? book.foods[item.foodID]?.name ?? "", icon(item))
        }
    }

    private func line(_ text: String, _ icon: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).font(.system(size: tightness > 1 ? 13 : 15, weight: .semibold)).frame(width: 20).accessibilityHidden(true)
            Text(text).font(.yard([26, 20, 16, 16, 13][tightness], bold: true)).minimumScaleFactor(0.7)
        }
    }
}

struct FixStart: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    @State private var time: Date
    @State private var problem: String?

    init(book: RaceBook) {
        self.book = book
        _time = State(initialValue: book.race.start)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("When did it start?").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Field(label: "Start time") {
                    DatePicker("Start time", selection: $time, in: ...Date.now).labelsHidden()
                }
                .environment(\.timeZone, book.race.timeZone)
                if book.race.scheduledStart <= .now {
                    Button("Use the planned time, \(book.race.scheduledStart.raceText(book.race, time: true))") { time = book.race.scheduledStart }.buttonStyle(SecondButton())
                }
                if let problem { Text(problem).font(.yard(13, bold: true)) }
                Button("Save") {
                    var ok = false
                    model.change(book) { ok = $0.fixStart(to: time, now: .now) }
                    if ok { dismiss() } else { problem = "The start can't be in the future or after the athlete came in from the first \(book.race.tracking.section)." }
                }
                .buttonStyle(MainButton())
                if book.canCancelStart {
                    Button("The race hasn't started") { model.change(book) { $0.cancelStart() }; dismiss() }.buttonStyle(SecondButton())
                }
                Button("Cancel") { dismiss() }.font(.yard(16, bold: true)).frame(minHeight: 44)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
