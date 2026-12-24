import SwiftUI
import YardCore

/// Temporary last page. The plan review goes here next.
struct RaceSavedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook
    var draft: RaceDraft?
    var back: (() -> Void)?

    var body: some View {
        SetupPage(title: book.race.name, message: "Saved on this phone. Reviewing and editing the whole plan on one page comes next.", back: back) {
            VStack(spacing: 12) {
                row("Start", start)
                if let town = book.race.town { row("Town", town.name) }
                row("Race type", kind)
                if let loop = book.race.loopMeters { row("Each loop", distance(loop)) }
                row("Track", tracking)
                row("Reminder", book.race.reminderAfter.map { $0 < 3600 ? "\(Int($0 / 60)) minutes" : $0 == 3600 ? "1 hour" : "\(Int($0 / 3600)) hours" } ?? "None")
                ForEach(book.plan.targets, id: \.startingLoop) { target in
                    row("Goals from \(book.race.tracking.section) \(target.startingLoop)", target.goal.text)
                }
                if let draft {
                    ForEach(draft.scheduled) { item in
                        if let food = book.foods[item.foodID] { row(food.name, item.text(food: food, section: draft.section)) }
                    }
                    ForEach(draft.sortedCaffeine) { pick in
                        if let food = book.foods[pick.foodID] { row("Caffeine", "\(draft.timeText(pick)): \(food.name), \(servingsText(pick.servings))") }
                    }
                }
                if !book.foods.isEmpty { row("Foods", "\(book.foods.count)") }
            }
            .padding(16)
            .background { RoundedRectangle(cornerRadius: 18).fill(Color(theme.card)).shadow(color: .black.opacity(0.07), radius: 9, y: 5) }
        } footer: {
            if back == nil { Button("New race") { model.startSetup() }.buttonStyle(MainButton()) }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            Text(value).font(.yard(14.5, bold: true)).foregroundStyle(Color(theme.cardInk))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var start: String {
        var style = Date.FormatStyle(date: .complete, time: .shortened)
        if let zone = book.race.town?.timeZone.flatMap(TimeZone.init(identifier:)) { style.timeZone = zone }
        return book.race.scheduledStart.formatted(style)
    }
    private func distance(_ meters: Double) -> String {
        let unit = book.race.unit
        return (meters / unit.meters).formatted(.number.precision(.fractionLength(0...2))) + (unit == .miles ? " miles" : " km")
    }
    private var kind: String {
        switch book.race.format {
        case .distance(let meters): distance(meters)
        case .fixedTime: "Fixed time"
        case .backyard: "Backyard"
        }
    }
    private var tracking: String {
        switch book.race.tracking {
        case .loop: "By loop"
        case .aidStation: "By aid station"
        case .time: "By time"
        case .noSplit: "No split"
        }
    }
}
