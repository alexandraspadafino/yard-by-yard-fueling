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

struct GoalsQuestion: View {
    @Environment(\.theme) private var theme
    @Binding var draft: RaceDraft
    let changeLater: () -> Void
    @State private var ideas: [Suggestion]?
    /// What the schedule already brings on loop 2.
    @State private var covered = Nutrients()

    private var countsHours: Bool {
        draft.race()?.fixedSection != nil || (draft.caffeine.isEmpty && !draft.scheduled.contains { if case .everyHours = $0.frequency { true } else { false } })
    }
    private var section: String { draft.tracking?.section ?? "loop" }

    var body: some View {
        StepField(label: "Carbs, g", step: 5, value: $draft.carbGoal)
        StepField(label: "Sodium, mg", step: 50, value: $draft.sodiumGoal)
        if draft.carbGoal != nil, draft.sodiumGoal != nil, draft.goal == nil {
            Text("Check these numbers. Carbs need to be more than 0, and neither can be that high.").font(.yard(13.5, bold: true))
        }
        if let goal = draft.goal {
            Button(draft.laterTarget.map { "From \(section) \($0.startingLoop): \($0.goal.text)" } ?? "Change it from a later \(section)", action: changeLater)
                .buttonStyle(OutlineButton())
            Text("Ideas for \(section) 2").font(.yard(16, bold: true)).padding(.top, 4)
            Group {
                if draft.foods.allSatisfy({ !$0.canSuggest || !$0.neededForSuggestions.isEmpty }) {
                    note("None of your foods can be suggested yet. Go back and fill in their carbs, sodium and caffeine.")
                } else if let ideas {
                    if ideas.isEmpty, goal.carbs - covered.carbs < 8 { note("Your schedule already covers the carbs for \(section) 2.") } else if ideas.isEmpty { note("None of your foods add up to these goals. You can still go on, or go back and add more foods.") } else { list(ideas) }
                } else { ProgressView() }
            }
            .task(id: goal) {
                // Waits for a pause in typing, and works off the main thread so the keyboard never stutters.
                guard (try? await Task.sleep(for: .milliseconds(250))) != nil else { return }
                let foods = draft.foods
                let base = draft.book()?.covered(inLoop: 2) ?? Nutrients()
                let found = await Task.detached { Suggester.suggest(foods: foods, goal: goal, covered: base, limit: 3) }.value
                if !Task.isCancelled { covered = base; ideas = found }
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
    }

    @ViewBuilder private func list(_ ideas: [Suggestion]) -> some View {
        Card {
            ForEach(Array(ideas.enumerated()), id: \.offset) { i, idea in
                if i > 0 { Rectangle().fill(Color(theme.line)).frame(height: 1) }
                VStack(spacing: 3) {
                    if !idea.meetsGoals { Text("Next closest to the goals").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }
                    Text(idea.names(draft.foods)).font(.yard(14.5, bold: true))
                    Text(LoopGoal(carbs: covered.carbs + idea.adds.carbs, sodium: covered.sodium + idea.adds.sodium).text).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .accessibilityElement(children: .combine)
            }
        }
        note(draft.scheduled.isEmpty ? "From your own foods. Anything you put on a schedule will be counted too, once you add it."
             : countsHours ? "From your own foods. Totals include your schedule for \(section) 2."
             : "From your own foods. Totals include your schedule for \(section) 2, except items set by the hour or clock, because \(section) times aren't known yet.")
    }
}

extension Suggestion {
    /// "2 × Gel + Banana"
    func names(_ foods: [Food]) -> String {
        foods.compactMap { f in servings[f.id].map { $0 > 1 ? "\($0) × \(f.name)" : f.name } }.joined(separator: " + ")
    }
}

/// For athletes who eat less, or more, as the race goes on.
struct LaterGoalsPage: View {
    let section: String
    let back: () -> Void
    /// nil keeps the same goals all race.
    let save: (LoopTarget?) -> Void
    private let hadOne: Bool
    @State private var from: Double?
    @State private var carbs: Double?
    @State private var sodium: Double?

    init(draft: RaceDraft, back: @escaping () -> Void, save: @escaping (LoopTarget?) -> Void) {
        section = draft.tracking?.section ?? "loop"
        self.back = back; self.save = save
        hadOne = draft.laterTarget != nil
        _from = State(initialValue: draft.laterTarget.map { Double($0.startingLoop) })
        // Starts from the athlete's own first goals.
        _carbs = State(initialValue: draft.laterTarget?.goal.carbs ?? draft.carbGoal)
        _sodium = State(initialValue: draft.laterTarget?.goal.sodium ?? draft.sodiumGoal)
    }

    private var target: LoopTarget? {
        guard let from, from >= 3, from <= 999, from == from.rounded(), let carbs, let sodium else { return nil }
        let goal = LoopGoal(carbs: carbs, sodium: sodium)
        return goal.isValid ? LoopTarget(startingLoop: Int(from), goal: goal) : nil
    }

    var body: some View {
        SetupPage(title: "Change it from a later \(section)", message: "These goals take over from the \(section) you pick, until the race ends.", back: back) {
            StepField(label: "Starting with \(section)", step: 1, least: 3, value: $from)
            if let from, from < 3 || from != from.rounded() { Text("Pick \(section) 3 or later.").font(.yard(13.5, bold: true)) }
            StepField(label: "Carbs, g", step: 5, value: $carbs)
            StepField(label: "Sodium, mg", step: 50, value: $sodium)
        } footer: {
            Button("Save") { save(target) }.buttonStyle(MainButton()).disabled(target == nil)
            if hadOne { Button("Keep the same goals all race") { save(nil) }.buttonStyle(OutlineButton()) }
        }
    }
}
