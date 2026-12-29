import SwiftUI
import YardCore

/// A number to type, with buttons to nudge it down or up.
struct StepField: View {
    @Environment(\.theme) private var theme
    let label: String
    let step: Double
    var least = 0.0
    var prompt = "Your number"
    @Environment(\.isGrouped) private var isGrouped
    @Binding var value: Double?

    var body: some View {
        HStack(alignment: isGrouped ? .center : .bottom, spacing: 8) {
            nudge("minus", "Less", -step)
            NumberField(label: label, prompt: prompt, value: $value)
            nudge("plus", "More", step)
        }
    }

    private func nudge(_ icon: String, _ word: String, _ change: Double) -> some View {
        Button { value = max(least, (value ?? 0) + change) } label: {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).frame(width: 52, height: 52)
                .background(ButtonShape())
        }
        .buttonStyle(StillButton())
        .foregroundStyle(Color(theme.onChoice))
        .accessibilityLabel("\(word): \(label)")
    }
}

/// The size of the bottle that goes out on every loop.
struct BottleField: View {
    @Binding var milliliters: Double?

    var body: some View {
        let unit = FluidUnit.current
        StepField(label: "Bottle size, \(unit.title)", step: unit == .ounces ? 2 : 50, prompt: "Your bottle",
                  value: Binding { milliliters.map { (unit.shown($0) * 100).rounded() / 100 } } set: { new in milliliters = new.flatMap { $0 > 0 && $0 <= 5000 ? unit.milliliters($0) : nil } })
    }
}

/// An optional fluid goal, typed in ounces or milliliters and kept in milliliters.
struct FluidGoalField: View {
    @Environment(AppModel.self) private var model
    @Binding var milliliters: Double?

    var body: some View {
        let unit = model.fluidUnit
        StepField(label: "Fluids, \(unit == .ounces ? "oz" : "mL")", step: unit == .ounces ? 4 : 100, prompt: "Optional",
                  value: Binding { milliliters.map { (unit.shown($0) * 100).rounded() / 100 } } set: { new in
                      // Taking it down to 0 is the same as not having one.
                      milliliters = new.flatMap { $0 > 0 ? unit.milliliters($0) : nil }
                  })
        Segments(options: [("Ounces", FluidUnit.ounces), ("Milliliters", .milliliters)], selection: Binding { model.fluidUnit } set: { model.fluidUnit = $0 })
    }
}

extension LoopGoal {
    var text: String {
        "\(carbs.formatted(.number.precision(.fractionLength(0...1)))) g carbs, \(sodium.formatted(.number.precision(.fractionLength(0)))) mg sodium"
            + (fluids.map { ", \(Nutrient.fluids.text($0, mayBeMore: false)) fluids" } ?? "")
    }
}

private let goalWarning = "Check these numbers. Carbs need to be more than 0, and none can be that high."

/// The goals question in setup. Changes during the race use GoalEditor.
struct GoalsQuestion: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Binding var draft: RaceDraft

    private var section: String { draft.section }

    var body: some View {
        FieldGroup {
            StepField(label: "Carbs, g", step: 5, value: $draft.carbGoal)
            RowLine()
            StepField(label: "Sodium, mg", step: 50, value: $draft.sodiumGoal)
            RowLine()
            FluidGoalField(milliliters: $draft.fluidGoal).padding(.bottom, 4)
        }
        if draft.carbGoal != nil, draft.sodiumGoal != nil, draft.goal == nil { Text(goalWarning).font(.yard(13, bold: true)) }
        if draft.foods.contains(where: \.isBottleCarbs) { Text("The carb goal is for food. Carbs in the bottle are extra.").font(.yard(13)).foregroundStyle(Color(theme.mutedInk)) }
        if draft.needsLoopTime {
            NumberField(label: "Usual minutes for one \(section)", prompt: "Optional", value: $draft.loopMinutes)
        }
        if let goal = draft.goal { amounts(goal) }
        later
        RangeNote(lines: ranges, source: TypicalRange.ultraSource)
    }

    private func amounts(_ goal: LoopGoal) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                line("Per \(section)", goal.text)
                if let hours = draft.sectionHours {
                    if hours != 1 {
                        line("Per hour", LoopGoal(carbs: (goal.carbs / hours).rounded(), sodium: goal.sodium / hours, fluids: goal.fluids.map { $0 / hours }).text)
                    } else if section != "hour" {
                        Text("Each \(section) is an hour, so it's the same per hour.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    }
                } else {
                    Text("Add your usual \(section) time to see this per hour.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
        }
    }

    private func line(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
            Text(text).font(.yard(16, bold: true))
        }
        .accessibilityElement(children: .combine)
    }

    /// Below 0 stands for an empty box, because 0 is a real sodium goal.
    private func later(_ part: WritableKeyPath<LoopGoal, Double>) -> Binding<Double?> {
        Binding { draft.laterTarget.flatMap { $0.goal[keyPath: part] < 0 ? nil : $0.goal[keyPath: part] } } set: { draft.laterTarget?.goal[keyPath: part] = $0 ?? -1 }
    }

    @ViewBuilder private var later: some View {
        if draft.laterTarget != nil {
            Text("Later in the race").font(.yard(16, bold: true)).padding(.top, 8)
            StepField(label: "Starting with \(section)", step: 1, least: 3,
                      value: Binding { draft.laterTarget.flatMap { $0.startingLoop > 0 ? Double($0.startingLoop) : nil } } set: { draft.laterTarget?.startingLoop = Int(min(999, $0 ?? 0)) })
            StepField(label: "Carbs from then, g", step: 5, value: later(\.carbs))
            StepField(label: "Sodium from then, mg", step: 50, value: later(\.sodium))
            if !draft.isAnswered(6), draft.goal != nil { Text("Fill in all three, starting with \(section) 3 or later.").font(.yard(13, bold: true)) }
            Button("Keep the same goals all race") { draft.laterTarget = nil }.buttonStyle(SecondButton())
        } else if let goal = draft.goal {
            Button("Change goals from a later \(section)") { draft.laterTarget = LoopTarget(startingLoop: 10, goal: LoopGoal(carbs: goal.carbs, sodium: goal.sodium)) }.buttonStyle(SecondButton())
        }
    }

    private var ranges: [String] {
        let hours = draft.sectionHours ?? 1
        func range(_ r: ClosedRange<Double>, _ unit: String) -> String { "\(Int(r.lowerBound.rounded())) to \(Int(r.upperBound.rounded())) \(unit)" }
        func text(_ r: ClosedRange<Double>, _ unit: String) -> String {
            range(r, unit) + " an hour" + (hours == 1 ? "" : ", or \(range(r.lowerBound * hours...r.upperBound * hours, unit)) a \(section)")
        }
        let unit = model.fluidUnit, fluids = TypicalRange.fluidsPerHour
        return ["Typical carbs in ultras: \(text(TypicalRange.carbsPerHour, "g")).",
                "Typical fluids: \(text(unit.shown(fluids.lowerBound)...unit.shown(fluids.upperBound), unit == .ounces ? "oz" : "mL")). More in heat.",
                "Sodium: This varies a lot from person to person."]
    }
}

/// Changes the goals from one loop on, during the race. Earlier loops keep their goals, and nothing logged changes.
struct GoalEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let book: RaceBook
    let fromLoop: Int
    @State private var carbs: Double?
    @State private var sodium: Double?
    @State private var fluids: Double?

    init(book: RaceBook, fromLoop: Int) {
        self.book = book
        self.fromLoop = fromLoop
        let current = book.plan.goal(forLoop: fromLoop)
        _carbs = State(initialValue: current?.carbs)
        _sodium = State(initialValue: current?.sodium)
        _fluids = State(initialValue: current?.fluids)
    }

    private var section: String { book.race.tracking.section }
    private var goal: LoopGoal? {
        guard let carbs, let sodium else { return nil }
        let goal = LoopGoal(carbs: carbs, sodium: sodium, fluids: fluids)
        return goal.isValid ? goal : nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("Change the goals").font(.yard(26, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Text("The new goals start with \(section) \(fromLoop). Earlier \(section)s keep their goals, and nothing you've logged changes.")
                    .font(.yard(13)).multilineTextAlignment(.center).foregroundStyle(Color(theme.mutedInk))
                StepField(label: "Carbs, g", step: 5, value: $carbs)
                StepField(label: "Sodium, mg", step: 50, value: $sodium)
                FluidGoalField(milliliters: $fluids)
                if carbs != nil, sodium != nil, goal == nil { Text(goalWarning).font(.yard(13, bold: true)) }
                Button("Save the goals") {
                    if let goal {
                        model.changeGoal(goal, fromLoop: fromLoop, of: book)
                        dismiss()
                    }
                }
                .buttonStyle(MainButton())
                .disabled(goal == nil)
                Button("Cancel") { dismiss() }.buttonStyle(SecondButton())
            }
            .foregroundStyle(Color(theme.ink))
            .padding(20)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
