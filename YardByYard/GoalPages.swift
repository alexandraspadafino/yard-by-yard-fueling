import SwiftUI
import YardCore

/// A number to type, with buttons to nudge it down or up.
struct StepField: View {
    @Environment(\.theme) private var theme
    let label: String
    let step: Double
    var least = 0.0
    @Binding var value: Double?

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            nudge("minus", "Less", -step)
            NumberField(label: label, prompt: "Your number", value: $value)
            nudge("plus", "More", step)
        }
    }

    private func nudge(_ icon: String, _ word: String, _ change: Double) -> some View {
        Button { value = max(least, (value ?? 0) + change) } label: {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).frame(width: 52, height: 52)
                .background(Color(theme.card), in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(theme.cardMutedInk), lineWidth: 1.5))
        }
        .buttonStyle(StillButton())
        .foregroundStyle(Color(theme.cardInk))
        .accessibilityLabel("\(word): \(label)")
    }
}

extension LoopGoal {
    var text: String { "\(carbs.formatted(.number.precision(.fractionLength(0...1)))) g carbs, \(sodium.formatted(.number.precision(.fractionLength(0)))) mg sodium" }
}

/// The goals question in setup: the same goal for every loop. Changes during the race use GoalEditor.
struct GoalsQuestion: View {
    @Environment(\.theme) private var theme
    @Binding var draft: RaceDraft

    var body: some View {
        StepField(label: "Carbs, g", step: 5, value: $draft.carbGoal)
        StepField(label: "Sodium, mg", step: 50, value: $draft.sodiumGoal)
        if draft.carbGoal != nil, draft.sodiumGoal != nil, draft.goal == nil {
            Text("Check these numbers. Carbs need to be more than 0, and neither can be that high.").font(.yard(13.5, bold: true))
        }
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

    init(book: RaceBook, fromLoop: Int) {
        self.book = book
        self.fromLoop = fromLoop
        let current = book.plan.goal(forLoop: fromLoop)
        _carbs = State(initialValue: current?.carbs)
        _sodium = State(initialValue: current?.sodium)
    }

    private var section: String { book.race.tracking.section }
    private var goal: LoopGoal? {
        guard let carbs, let sodium else { return nil }
        let goal = LoopGoal(carbs: carbs, sodium: sodium)
        return goal.isValid ? goal : nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("Change the goals").font(.yard(22, bold: true, as: .title2)).accessibilityAddTraits(.isHeader)
                Text("The new goals start with \(section) \(fromLoop). Earlier \(section)s keep their goals, and nothing you've logged changes.")
                    .font(.yard(14)).multilineTextAlignment(.center).foregroundStyle(Color(theme.mutedInk))
                StepField(label: "Carbs, g", step: 5, value: $carbs)
                StepField(label: "Sodium, mg", step: 50, value: $sodium)
                if carbs != nil, sodium != nil, goal == nil {
                    Text("Check these numbers. Carbs need to be more than 0, and neither can be that high.").font(.yard(13.5, bold: true))
                }
                Button("Save the goals") {
                    if let goal {
                        model.changeGoal(goal, fromLoop: fromLoop, of: book)
                        dismiss()
                    }
                }
                .buttonStyle(MainButton())
                .disabled(goal == nil)
                Button("Cancel") { dismiss() }.buttonStyle(OutlineButton())
            }
            .padding(20)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}
