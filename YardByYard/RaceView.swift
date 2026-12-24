import SwiftUI
import YardCore

/// Race day. The colors follow the sun at the race's town.
struct RaceView: View {
    @Environment(AppModel.self) private var model
    let book: RaceBook

    /// Lets tests look at the screen at night.
    private static var testClock: SunClock? {
        #if DEBUG
        if CommandLine.arguments.contains("-atNight") { return .midnight }
        #endif
        return nil
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { time in
            let theme = Theme(Self.testClock ?? book.race.sunClock(at: time.date))
            Group {
                if book.race.actualStart == nil { StartPage(book: book, now: time.date) } else { UnderWayPage(book: book, now: time.date) }
            }
            .environment(\.theme, theme)
            .preferredColorScheme(theme.isDark ? .dark : .light)
        }
    }
}

/// Rolling hills with the sun, or at night the stars and a headlamp.
struct RaceHero: View {
    @Environment(\.theme) private var theme
    let title: String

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
                    dot(300, 70 + 118 * (1 - theme.sunHeight), 26, Color(theme.sun))
                    for (x, y) in [(236, 30), (268, 68), (300, 20), (352, 86), (210, 74), (372, 46)] as [(CGFloat, CGFloat)] {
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
                Text(title).font(.yard(44, bold: true, as: .largeTitle)).foregroundStyle(Color(theme.skyInk))
                    .minimumScaleFactor(0.6).lineLimit(1).padding(.leading, 18).padding(.top, top + 12)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(height: 190 + top).offset(y: -top)
        }
        .frame(height: 190)
    }
}

/// Hero on top, content below, main button always in reach.
struct RacePage<Content: View, Footer: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            RaceHero(title: title)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18).padding(.vertical, 10)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 8) { footer }.padding(.horizontal, 18).padding(.vertical, 10)
        }
        .foregroundStyle(Color(theme.ink))
        .background(Color(theme.background).ignoresSafeArea())
    }
}

/// What the plan calls for in one loop.
struct LoopPlan: View {
    @Environment(\.theme) private var theme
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
                if book.hasUnplacedItems(inLoop: loop) {
                    RowLine()
                    Text("Items set by the hour or clock show up here once \(section) \(loop) begins.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)).padding(.vertical, 9)
                }
            }
        }
    }

    private func detail(_ item: DueItem) -> String {
        (item.servings.map(servingsText) ?? "Amount not listed") + (item.isCaffeine ? ", caffeine" : item.place == .carried ? ", carried" : ", at the stop")
    }

    private func line(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.yard(14.5, bold: true))
            Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 9)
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

    private var section: String { book.race.tracking.section }

    var body: some View {
        RacePage(title: "\(section.capitalized) 1") {
            Text(book.race.name).font(.yard(18, bold: true))
            Text(book.race.scheduledStart.raceText(book.race)).font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            Text("Nothing to take on \(section) 1").font(.yard(18, bold: true)).padding(.top, 4)
            Text(book.race.advancesByClock ? "Fueling starts with \(section) 2." : "Fueling starts when the athlete comes in from \(section) 1.").font(.yard(14.5))
            Text("Up next, \(section) 2").font(.yard(14.5, bold: true)).padding(.top, 4)
            LoopPlan(book: book, loop: 2)
            Button("See or change the plan") { model.changePlan(of: book) }.buttonStyle(OutlineButton())
            Button("Delete this race") { confirmsDelete = true }
                .font(.yard(14, bold: true)).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Color(theme.mutedInk))
        } footer: {
            Button("Start race") {
                // An early tap while looking around shouldn't start a race that's hours away.
                if abs(book.race.scheduledStart.timeIntervalSinceNow) > 3600 { confirmsStart = true } else { start() }
            }
            .buttonStyle(MainButton())
            Text("Started already? You can fix the start time after.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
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

    private func start() { model.change(book) { $0.start(at: .now) } }
}

/// The race has started. The goals, totals and "Athlete is in" are built next.
struct UnderWayPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var fixesStart = false

    var body: some View {
        let loop = book.currentLoop(at: now), section = book.race.tracking.section
        RacePage(title: "\(section.capitalized) \(loop)") {
            Text(book.race.name).font(.yard(18, bold: true))
            Text(book.race.start, style: .timer).font(.yard(40, bold: true, as: .largeTitle)).monospacedDigit().accessibilityLabel("Race time")
            HStack {
                Text("Started at \(book.race.start.raceText(book.race, time: true))").font(.yard(14.5))
                Spacer()
                Button("Fix start time") { fixesStart = true }.font(.yard(14.5, bold: true)).frame(minHeight: 44)
            }
            if loop == 1 {
                Text("Nothing to take on \(section) 1").font(.yard(18, bold: true))
                Text("Up next, \(section) 2").font(.yard(14.5, bold: true))
                LoopPlan(book: book, loop: 2)
            } else {
                Text("This \(section)").font(.yard(14.5, bold: true))
                LoopPlan(book: book, loop: loop)
            }
            Button("See or change the plan") { model.changePlan(of: book) }.buttonStyle(OutlineButton())
            Text("Logging food and “Athlete is in” are the next part being built.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
        } footer: { EmptyView() }
        .sheet(isPresented: $fixesStart) { FixStart(book: book).environment(\.theme, theme).presentationDetents([.medium, .large]) }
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
                Text("When did it start?").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Field(label: "Start time") {
                    DatePicker("Start time", selection: $time, in: ...Date.now).labelsHidden()
                }
                .environment(\.timeZone, book.race.timeZone)
                if book.race.scheduledStart <= .now {
                    Button("Use the planned time, \(book.race.scheduledStart.raceText(book.race, time: true))") { time = book.race.scheduledStart }.buttonStyle(OutlineButton())
                }
                if let problem { Text(problem).font(.yard(13.5, bold: true)) }
                Button("Save") {
                    var ok = false
                    model.change(book) { ok = $0.fixStart(to: time, now: .now) }
                    if ok { dismiss() } else { problem = "The start can't be in the future or after the athlete came in from the first \(book.race.tracking.section)." }
                }
                .buttonStyle(MainButton())
                if book.canCancelStart {
                    Button("The race hasn't started") { model.change(book) { $0.cancelStart() }; dismiss() }.buttonStyle(OutlineButton())
                }
                Button("Cancel") { dismiss() }.font(.yard(15, bold: true)).frame(minHeight: 44)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
