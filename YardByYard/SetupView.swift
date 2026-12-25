import SwiftUI
import YardCore

/// Setup layout: the trail on top, a rounded sheet of content, and the button pinned at the bottom.
struct SetupPage<Content: View, Footer: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    var message: String?
    var step: Int?
    var back: (() -> Void)?
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    static var steps: Int { 9 }

    var body: some View {
        GeometryReader { screen in
            let top = screen.safeAreaInsets.top, trail = 170 + top
            ScrollView {
                VStack(spacing: 0) {
                    TrailScene(progress: step.map { Double($0) / Double(Self.steps) }).frame(height: trail)
                    VStack(spacing: 14) {
                        Text(title).font(.yard(27, bold: true, as: .title)).accessibilityAddTraits(.isHeader)
                        if let message { Text(message).font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk)) }
                        content
                    }
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color(theme.ink))
                    .padding(.horizontal, 18).padding(.vertical, 24)
                    .frame(maxWidth: .infinity, minHeight: max(0, screen.size.height + top - trail + 22))
                    .background(Color(theme.background), in: UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26))
                    .padding(.top, -22)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .top) { header }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) { footer }.padding(.horizontal, 18).padding(.vertical, 10).background(Color(theme.background))
        }
        .background(Color(theme.background).ignoresSafeArea())
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                if let back { Button(action: back) { pill("‹ Back") }.buttonStyle(.plain).accessibilityLabel("Back") }
                Spacer()
            }
            if let step {
                GeometryReader { bar in
                    Capsule().fill(Color(theme.accent)).frame(width: bar.size.width * CGFloat(step) / CGFloat(Self.steps))
                }
                .frame(height: 8).padding(3).background(Color(theme.card), in: .capsule)
                .accessibilityElement().accessibilityLabel("Setup progress").accessibilityValue("Question \(step) of \(Self.steps)")
            }
        }
        .padding(.horizontal, 18).padding(.top, 6)
    }

    private func pill(_ text: String) -> some View {
        Text(text).font(.yard(14, bold: true)).foregroundStyle(Color(theme.cardInk))
            .padding(.horizontal, 14).frame(minHeight: 44).background(Color(theme.card), in: .capsule)
    }
}

struct SetupView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let draft = model.draft {
            // Falls back to the last answers, because SwiftUI can still read this for a moment after setup finishes.
            Questions(draft: Binding { model.draft ?? draft } set: { if model.draft != nil { model.draft = $0 } })
        }
    }
}

private struct Questions: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var draft: RaceDraft
    @FocusState private var isTyping: Bool
    @State private var isSearching = false
    @State private var searchFailedFor: String?
    @State private var foodPage: FoodPage?
    @State private var planPage: PlanPage?
    @State private var editing: PlanReview.Part?
    /// The questions reopened from the plan review. The last one leads back to it.
    @State private var reopened: ClosedRange<Int>?

    var body: some View {
        switch foodPage {
        case nil:
            if let planPage { planPageView(planPage) } else if draft.step >= 10 {
                PlanReview(draft: $draft, editing: $editing, isChange: model.changingBook != nil, canEditRace: model.changingBook?.race.actualStart == nil,
                           back: { if model.changingBook != nil { model.cancelChange() } else { back() } }, open: { planPage = $0 },
                           editRace: { reopen(1...5) }, editFoods: { reopen(6...6) }, done: { model.finishSetup() })
            } else { question }
        case .add: AddFoodPage(back: { foodPage = nil }, open: { foodPage = $0 })
        case .barcode: BarcodePage(back: { foodPage = .add }, open: { foodPage = $0 })
        case .check(let food, let isNew, let note):
            FoodForm(food: food, isNew: isNew, note: note, back: { foodPage = isNew ? .add : nil }) { saved in
                if let i = draft.foods.firstIndex(where: { $0.id == saved.id }) { draft.foods[i] = saved } else { draft.foods.append(saved) }
                foodPage = nil
            } delete: {
                draft.removeFood(food.id)
                foodPage = nil
            }
        }
    }

    @ViewBuilder private func planPageView(_ page: PlanPage) -> some View {
        let close = { planPage = nil }
        switch page {
        case .laterGoals:
            LaterGoalsPage(draft: draft, back: close) { draft.laterTarget = $0; planPage = nil }
        case .caffeine(let old):
            CaffeinePage(draft: draft, pick: old, back: close) { new in
                draft.caffeine = draft.caffeine.filter { $0.id != new.id } + [new]
                planPage = nil
            } delete: {
                draft.caffeine.removeAll { $0.id == old?.id }
                planPage = nil
            }
        case .schedule(let old):
            SchedulePage(draft: draft, item: old, back: close) { new in
                if let i = draft.scheduled.firstIndex(where: { $0.id == new.id }) { draft.scheduled[i] = new } else { draft.scheduled.append(new) }
                planPage = nil
            } delete: {
                draft.scheduled.removeAll { $0.id == old?.id }
                planPage = nil
            } addFood: { planPage = nil; foodPage = .add }
        }
    }

    private var question: some View {
        SetupPage(title: title, message: message, step: reopened == nil ? draft.step : nil, back: back) {
            Group {
                switch draft.step {
                case 1: name
                case 2: whenAndWhere
                case 3: kind
                case 4: tracking
                case 5: reminder
                case 6: FoodList(foods: $draft.foods) { foodPage = $0 }
                case 7: GoalsQuestion(draft: $draft) { isTyping = false; planPage = .laterGoals }
                case 8: CaffeineQuestion(draft: draft, open: { planPage = $0 }, addFood: { foodPage = .add })
                default: ScheduleQuestion(draft: draft) { planPage = $0 }
                }
            }
            .focused($isTyping)
        } footer: {
            Button(action: next) {
                if isSearching { ProgressView().tint(Color(theme.onButton)) } else { Text(nextTitle) }
            }
            .buttonStyle(MainButton())
            .disabled(!draft.isAnswered(draft.step) || isSearching)
        }
    }

    private var title: String {
        ["What's the race?", "When and where?", "What kind of race?", "How do you want to track?", "Want a reminder?", "What are you fueling with?", "How much per \(section)?",
         "When do you want caffeine?", "Anything on a schedule?"][min(max(draft.step, 1), 9) - 1]
    }
    private var section: String { draft.section }
    private var nextTitle: String { reopened?.upperBound == draft.step ? "Back to the plan" : draft.step == 8 && draft.caffeine.isEmpty ? "No caffeine" : draft.step == 9 ? "See my plan" : "Next" }
    private var message: String? {
        switch draft.step {
        case 5: "The phone alerts you if nothing has been logged for this long, starting with \(section) 2."
        case 6: "Add everything in your plan. Star your favorites."
        case 7: "Your goals, starting with \(section) 2."
        case 8: "Pick the times. The app brings it up on the \(section) when each time comes."
        case 9: "Sodium pills, electrolytes, carb powder, water and caffeine."
        default: nil
        }
    }

    // MARK: Moving between questions

    private func go(to step: Int) {
        isTyping = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) { draft.step = step }
    }

    private func reopen(_ steps: ClosedRange<Int>) {
        reopened = steps
        draft.step = steps.lowerBound
    }

    private func back() {
        if reopened?.lowerBound == draft.step { reopened = nil; return go(to: 10) }
        if draft.step > 1 { go(to: draft.step - 1) } else { isTyping = false; model.leaveSetup() }
    }

    private func next() {
        isTyping = false
        if draft.step == 2 { return findTown() }
        if reopened?.upperBound == draft.step { reopened = nil; return go(to: 10) }
        go(to: draft.step + 1)
    }

    private func findTown() {
        let name = draft.town.trimmingCharacters(in: .whitespacesAndNewlines)
        // Nothing to look up, already found, or the athlete chose to go on without it.
        if name.isEmpty || draft.foundTown != nil || searchFailedFor == name { return go(to: 3) }
        isSearching = true
        Task {
            let found = await TownLookup.find(name)
            isSearching = false
            guard model.draft?.step == 2, draft.town.trimmingCharacters(in: .whitespacesAndNewlines) == name else { return }
            if let found { draft.foundTown = found; go(to: 3) } else { searchFailedFor = name }
        }
    }

    // MARK: Questions

    private var name: some View {
        let found = RaceCatalog.matches(draft.name)
        return VStack(spacing: 14) {
            Field(label: "Race name") {
                TextField("Race name", text: $draft.name, prompt: Text("Race name").foregroundStyle(Color(theme.cardMutedInk))).textInputAutocapitalization(.words).submitLabel(.done)
            }
            if !found.isEmpty, !found.contains(where: { $0.name == draft.name }) {
                Card {
                    ForEach(found) { race in
                        if race.id != found.first?.id { RowLine() }
                        PlanRow(title: race.name, detail: "\(race.town.name), \(race.miles.formatted(.number.precision(.fractionLength(0...1)))) miles") {
                            draft.pick(race)
                        }
                    }
                }
                Text("Tap your race to fill in the details, or keep typing if it isn't here.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            }
        }
    }

    /// The pickers show the race's own clock, so they work in a fixed time zone. The town's time zone is applied when the race is saved.
    private static let clock: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        return c
    }()

    private var start: Binding<Date> {
        Binding { Self.clock.date(from: draft.start) ?? .now } set: {
            draft.start = Self.clock.dateComponents([.year, .month, .day, .hour, .minute], from: $0)
        }
    }

    @ViewBuilder private var whenAndWhere: some View {
        Group {
            Field(label: "Date") { DatePicker("Date", selection: start, displayedComponents: .date).labelsHidden() }
            Field(label: "Start time") { DatePicker("Start time", selection: start, displayedComponents: .hourAndMinute).labelsHidden() }
        }
        .environment(\.timeZone, .gmt)
        .environment(\.calendar, Self.clock)
        .environment(\.colorScheme, .light)
        Field(label: "Town (for sunrise and sunset)") {
            TextField("Town", text: $draft.town, prompt: Text("Town and state").foregroundStyle(Color(theme.cardMutedInk)))
                .textInputAutocapitalization(.words).autocorrectionDisabled().submitLabel(.done).accessibilityLabel("Town")
                .onChange(of: draft.town) { draft.foundTown = nil; searchFailedFor = nil }
        }
        if searchFailedFor != nil {
            Text("That town couldn't be found. Check the spelling or your signal, or tap Next to go on without it.").font(.yard(13.5))
        }
    }

    @ViewBuilder private var kind: some View {
        let unit = draft.unit == .miles ? "miles" : "km"
        HStack(spacing: 8) {
            Tile(title: "Distance", icon: "flag", isOn: draft.kind == .distance) { draft.choose(.distance) }
            Tile(title: "Fixed time", icon: "timer", isOn: draft.kind == .fixedTime) { draft.choose(.fixedTime) }
            Tile(title: "Backyard", icon: "arrow.clockwise", isOn: draft.kind == .backyard) { draft.choose(.backyard) }
        }
        .fixedSize(horizontal: false, vertical: true)
        switch draft.kind {
        case nil: EmptyView()
        case .distance:
            Text("50K, 100K, 100 miles and so on.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            HStack(alignment: .bottom, spacing: 10) {
                NumberField(label: "Race, \(unit)", value: $draft.raceDistance)
                NumberField(label: "Each loop, \(unit)", prompt: "If any", value: $draft.loopDistance)
            }
        case .fixedTime:
            Text("6, 12, 24 hours or more.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            NumberField(label: "How far is each loop? (\(unit))", value: $draft.loopDistance)
        case .backyard:
            Text("One loop every hour until one runner is left. A loop is \(draft.unit == .miles ? "4.17 miles" : "6.71 km").").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            NumberField(label: "How far is each loop? (\(unit))", value: $draft.loopDistance)
        }
        if draft.kind != nil {
            Segments(options: [("Miles", DistanceUnit.miles), ("Kilometers", .kilometers)],
                     selection: Binding { draft.unit } set: { isTyping = false; draft.use($0) })
        }
    }

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    private var tracking: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            Tile(title: "By loop", icon: "arrow.clockwise", isOn: draft.tracking == .loop) { draft.tracking = .loop }
            Tile(title: "By aid station", icon: "mappin.and.ellipse", isOn: draft.tracking == .aidStation) { draft.tracking = .aidStation }
            Tile(title: "By time", detail: "Every hour", icon: "timer", isOn: draft.tracking == .time(hours: 1)) { draft.tracking = .time(hours: 1) }
            Tile(title: "No split", detail: "One total", icon: "minus", isOn: draft.tracking == .noSplit) { draft.tracking = .noSplit }
        }
    }

    @ViewBuilder private var reminder: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach([("No reminder", nil), ("45 minutes", 2700), ("1 hour", 3600), ("2 hours", 7200)] as [(String, TimeInterval?)], id: \.0) { title, time in
                Tile(title: title, icon: time == nil ? "bell.slash" : "bell", isOn: draft.reminderAfter == time) {
                    draft.reminderAfter = time
                    if time != nil { Task { await model.reminders.ask() } }
                }
            }
        }
        if draft.reminderAfter != nil { BlockedNote() }
    }
}
