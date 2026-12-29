import SwiftUI
import YardCore

/// "52:10" or "1:04:09".
func clockText(_ time: TimeInterval) -> String {
    Duration.seconds(time.rounded(.down)).formatted(.time(pattern: time < 3600 ? .minuteSecond : .hourMinuteSecond))
}

/// Clocks for the main screen: the one that matters now large, the whole race small.
struct ClockCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.tightness) private var tightness
    let book: RaceBook
    let now: Date

    var body: some View {
        // The last 10 minutes of a backyard loop stand out.
        let isClosing = book.loopCloses(at: now).map { $0.timeIntervalSince(now) <= 600 } ?? false
        let ink = isClosing ? theme.onAccent : theme.cardInk, muted = isClosing ? theme.onAccent : theme.cardMutedInk
        // The countdown goes beside its title when there's less room.
        let row = tightness > 0 ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        VStack(alignment: .leading, spacing: tightness > 0 ? 2 : 6) {
            let main = main
            row {
                Text(main.title).font(.yard(16, bold: true)).foregroundStyle(Color(muted))
                if tightness > 0 { Spacer(minLength: 0) }
                main.value.font(.yard([56, 40, 34, 26, 26][tightness], bold: true, as: .largeTitle)).multilineTextAlignment(tightness > 0 ? .trailing : .leading).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            }
            .accessibilityElement(children: .combine)
            ForEach(Array(small.enumerated()), id: \.offset) { _, text in
                text.font(.yard(tightness > 1 ? 13 : 16)).monospacedDigit().foregroundStyle(Color(muted))
            }
        }
        .foregroundStyle(Color(ink))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, [12, 8, 6, 5, 3][tightness])
        .background(Color(isClosing ? theme.accent : theme.card), in: .rect(cornerRadius: 16))
    }

    private func left(until date: Date) -> Text { Text(timerInterval: min(.now, date)...date, countsDown: true) }

    private var main: (title: String, value: Text) {
        let loop = book.currentLoop(at: now), section = book.race.tracking.section.capitalized
        if let rest = book.breakNow(at: now) {
            return rest.until.map { ("\(section) \(loop) starts in", left(until: $0)) } ?? ("Break", Text(rest.since, style: .timer))
        }
        if let closes = book.loopCloses(at: now) {
            return closes > now ? ("\(section) \(loop) closes in", left(until: closes)) : ("\(section) \(loop) closed at", Text(closes.raceText(book.race, time: true)))
        }
        if let began = book.loopBegan { return ("Time on \(book.race.tracking.section) \(loop)", Text(began, style: .timer)) }
        return ("Race time", Text(book.race.start, style: .timer))
    }

    private var small: [Text] {
        var out: [Text] = []
        if let rest = book.breakNow(at: now), rest.until != nil { out.append(Text("Break ") + Text(rest.since, style: .timer)) }
        if main.title != "Race time" { out.append(Text("Race time ") + Text(book.race.start, style: .timer)) }
        func countdown(_ what: String, _ length: TimeInterval?) {
            guard let end = length.map({ book.race.start.addingTimeInterval($0) }), end > now else { return }
            out.append(Text("\(what) ") + left(until: end))
        }
        countdown("Time left", book.race.length)
        countdown("Cut-off in", book.race.cutoff)
        return out
    }
}

/// In a backyard race, when the break has to end.
private struct NextLoop: View {
    let book: RaceBook
    let rest: Break

    var body: some View {
        if let until = rest.until {
            (Text("\(book.race.tracking.section.capitalized) \(book.log.currentLoop) starts in ") + Text(timerInterval: min(.now, until)...until, countsDown: true).bold())
                .font(.yard(16)).monospacedDigit().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// One line on the "Athlete is in" page, so the break is timed without another tap.
struct BreakLine: View {
    let book: RaceBook
    let rest: Break

    var body: some View {
        HStack(spacing: 14) {
            (Text("Break ") + Text(rest.since, style: .timer)).font(.yard(16, bold: true)).monospacedDigit().fixedSize()
            NextLoop(book: book, rest: rest)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Averages over the finished loops.
struct AverageTimes: View {
    @Environment(\.theme) private var theme
    let book: RaceBook
    let now: Date

    var body: some View {
        let times = book.loopTimes(at: now), running = times.compactMap(\.running), rests = times.compactMap(\.rest)
        if !times.isEmpty {
            Card {
                HStack(alignment: .top, spacing: 18) {
                    figure("Average \(book.race.tracking.section)", running.isEmpty ? "–" : clockText(running.reduce(0, +) / Double(running.count)))
                    figure("Average break", rests.isEmpty ? "–" : clockText(rests.reduce(0, +) / Double(rests.count)))
                    figure("All breaks", rests.isEmpty ? "–" : clockText(rests.reduce(0, +)))
                }
                .padding(.vertical, 10)
            }
        }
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
                Text("Fix \(book.race.tracking.section) \(time.loop)").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Field(label: "Came in") { DatePicker("Came in", selection: $cameIn, in: ...Date.now).labelsHidden() }
                if book.clockStartsLoops {
                    Text("In a backyard race, the break ends when the next loop starts.").font(.yard(16))
                } else if wentOut != nil {
                    Field(label: "Went out") {
                        DatePicker("Went out", selection: Binding { wentOut ?? cameIn } set: { wentOut = $0 }, in: ...Date.now).labelsHidden()
                    }
                } else {
                    Button("Add when they went out") { wentOut = cameIn }.buttonStyle(SecondButton())
                }
                if let problem { Text(problem).font(.yard(13, bold: true)) }
                Button("Save") {
                    if model.fixTimes(book, loop: time.loop, cameIn: cameIn, wentOut: wentOut) { dismiss() } else {
                        problem = "These times don't fit between the ones before and after. Check both, and the date."
                    }
                }
                .buttonStyle(MainButton())
                Button("Cancel") { dismiss() }.font(.yard(16, bold: true)).frame(minHeight: 44)
            }
            .environment(\.timeZone, book.race.timeZone)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.ink))
            .padding(18)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
