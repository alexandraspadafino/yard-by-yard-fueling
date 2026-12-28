import SwiftUI
import YardCore

/// "52:10" or "1:04:09".
func clockText(_ time: TimeInterval) -> String {
    Duration.seconds(time.rounded(.down)).formatted(.time(pattern: time < 3600 ? .minuteSecond : .hourMinuteSecond))
}

/// Running clocks for the main screen: this loop or this break, and the whole race.
struct ClockCard: View {
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date

    var body: some View {
        let loop = book.log.currentLoop, section = book.race.tracking.section, rest = book.breakNow(at: now)
        Card {
            HStack(alignment: .top, spacing: 18) {
                if let rest { clock("Break", Text(rest.since, style: .timer)) }
                else if loop > 1, !book.race.advancesByClock {
                    clock("\(section.capitalized) \(loop) time", book.loopBegan.map { Text($0, style: .timer) } ?? Text("Not recorded"))
                }
                clock("Race time", Text(book.race.start, style: .timer))
            }
            .padding(.vertical, 10)
            if let rest { NextLoop(book: book, rest: rest).padding(.bottom, 10) }
        }
    }

    private func clock(_ title: String, _ value: Text) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            value.font(.yard(21, bold: true, as: .title2)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// In a backyard race, when the break has to end.
private struct NextLoop: View {
    let book: RaceBook
    let rest: Break

    var body: some View {
        if let until = rest.until {
            (Text("\(book.race.tracking.section.capitalized) \(book.log.currentLoop) starts in ") + Text(timerInterval: min(.now, until)...until, countsDown: true).bold())
                .font(.yard(14.5)).monospacedDigit().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// One line on the "Athlete is in" page, so the break is timed without another tap.
struct BreakLine: View {
    let book: RaceBook
    let rest: Break

    var body: some View {
        HStack(spacing: 14) {
            (Text("Break ") + Text(rest.since, style: .timer)).font(.yard(18, bold: true)).monospacedDigit().fixedSize()
            NextLoop(book: book, rest: rest)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Every finished loop: when the athlete came in, how long the loop took and how long the break was.
struct TimesList: View {
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date
    @State private var fixing: LoopTimes?

    var body: some View {
        let times = book.loopTimes(at: now), section = book.race.tracking.section
        Text("Started at \(book.race.start.raceText(book.race, time: true))").font(.yard(14.5))
            .sheet(item: $fixing) { FixTimes(book: book, time: $0).environment(\.theme, theme) }
        if times.isEmpty {
            Text("Times show up here once the athlete comes in from \(section) 1.").font(.yard(14.5))
        } else {
            let running = times.compactMap(\.running), rests = times.compactMap(\.rest)
            Card {
                HStack(alignment: .top, spacing: 18) {
                    figure("Average \(section)", running.isEmpty ? "–" : clockText(running.reduce(0, +) / Double(running.count)))
                    figure("Average break", rests.isEmpty ? "–" : clockText(rests.reduce(0, +) / Double(rests.count)))
                    figure("All breaks", rests.isEmpty ? "–" : clockText(rests.reduce(0, +)))
                }
                .padding(.vertical, 10)
            }
            Text("Tap a time to fix it.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            Card {
                ForEach(times.reversed()) { time in
                    if time.id != times.last?.id { RowLine() }
                    PlanRow(title: "\(section.capitalized) \(time.loop): \(time.running.map(clockText) ?? "not recorded")", detail: detail(time)) { fixing = time }
                }
            }
        }
    }

    private func detail(_ time: LoopTimes) -> String {
        let rest = book.breakNow(at: now) != nil && time.loop == book.log.currentLoop - 1 ? "on break now"
            : time.rest.map { "break \(clockText($0))" } ?? (book.hasEnded && time.loop == book.log.currentLoop - 1 ? nil : "break not recorded")
        return ["In at \(time.cameIn.raceText(book.race, time: true))", rest].compactMap { $0 }.joined(separator: ", ")
    }

    private func figure(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            Text(value).font(.yard(16, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct FixTimes: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    let time: LoopTimes
    @State private var cameIn: Date
    @State private var wentOut: Date?
    @State private var problem: String?

    init(book: RaceBook, time: LoopTimes) {
        self.book = book; self.time = time
        _cameIn = State(initialValue: time.cameIn)
        _wentOut = State(initialValue: book.clockStartsLoops ? nil : time.wentOut)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("Fix \(book.race.tracking.section) \(time.loop)").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Field(label: "Came in") { DatePicker("Came in", selection: $cameIn, in: ...Date.now).labelsHidden() }
                if book.clockStartsLoops {
                    Text("In a backyard race, the break ends when the next loop starts.").font(.yard(14.5))
                } else if wentOut != nil {
                    Field(label: "Went out") {
                        DatePicker("Went out", selection: Binding { wentOut ?? cameIn } set: { wentOut = $0 }, in: ...Date.now).labelsHidden()
                    }
                } else {
                    Button("Add when they went out") { wentOut = cameIn }.buttonStyle(OutlineButton())
                }
                if let problem { Text(problem).font(.yard(13.5, bold: true)) }
                Button("Save") {
                    if model.fixTimes(book, loop: time.loop, cameIn: cameIn, wentOut: wentOut) { dismiss() } else {
                        problem = "These times don't fit between the ones before and after. Check both, and the date."
                    }
                }
                .buttonStyle(MainButton())
                Button("Cancel") { dismiss() }.font(.yard(15, bold: true)).frame(minHeight: 44)
            }
            .environment(\.timeZone, book.race.timeZone)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
