import SwiftUI
import YardCore

/// Setup layout: a strip of trail on top, a rounded sheet of content, and the button pinned at the bottom.
struct SetupPage<Content: View, Footer: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    var message: String?
    /// Which question this is, out of how many. nil for pages that aren't a step.
    var step: Int?
    var steps = 1
    var back: (() -> Void)?
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    /// True once the page has moved up behind the buttons at the top.
    @State private var isScrolled = false
    @State private var hasKeyboard = false

    var body: some View {
        GeometryReader { screen in
            let top = screen.safeAreaInsets.top, trail = 100 + top
            ScrollView {
                VStack(spacing: 0) {
                    TrailScene().frame(height: trail)
                    VStack(alignment: .leading, spacing: 16) {
                        Text(title).font(.yard(26, bold: true, as: .title)).accessibilityAddTraits(.isHeader)
                        if let message { Text(message).font(.yard(13)).foregroundStyle(Color(theme.mutedInk)) }
                        content
                    }
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(Color(theme.ink))
                    .padding(.horizontal, 16).padding(.vertical, 24)
                    .frame(maxWidth: .infinity, minHeight: max(0, screen.size.height + top - trail + 22), alignment: .topLeading)
                    .background(Color(theme.background), in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))
                    .padding(.top, -22)
                }
                .background(GeometryReader { page in
                    let up = page.frame(in: .global).minY < -4
                    Color.clear.onChange(of: up, initial: true) { isScrolled = up }
                })
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .top) { header }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Both leave room for the Done button that floats above the keyboard.
            if Footer.self == EmptyView.self {
                Color.clear.frame(height: hasKeyboard ? 50 : 0)
            } else {
                VStack(spacing: 8) { footer }.padding(.horizontal, 16).padding(.vertical, 10)
                    .padding(.bottom, hasKeyboard ? 50 : 0).background(Color(theme.background))
            }
        }
        .background(Color(theme.background).ignoresSafeArea())
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in hasKeyboard = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in hasKeyboard = false }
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
                if let back { Button(action: back) { Pill { Text("‹ Back") } }.buttonStyle(.plain).accessibilityLabel("Back") }
                Spacer()
                HomeButton()
            }
            if let step {
                GeometryReader { bar in
                    Capsule().fill(Color(theme.accent)).frame(width: bar.size.width * CGFloat(step) / CGFloat(steps))
                }
                .frame(height: 8).padding(3).background(Color(theme.card), in: .capsule)
                .accessibilityElement().accessibilityLabel("Setup progress").accessibilityValue("Question \(step) of \(steps)")
            }
        }
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 8)
        .background { if isScrolled { Color(theme.background).ignoresSafeArea(edges: .top) } }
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

struct Questions: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var draft: RaceDraft
    @FocusState private var isTyping: Bool
    @State private var isSearching = false
    @State private var searchFailedFor: String?
    @State private var foodPage: FoodPage?
    @State private var planPage: PlanPage?
    /// The page of this race's copy of the profile that's open.
    @State private var profileStep: Int?
    /// The questions reopened from the plan review. The last one leads back to it.
    @State private var reopened: ClosedRange<Int>?
    @State private var typesDistance = false
    @State private var typesHours = false
    @State private var changesBackyardLoop = false

    private var step: Int { draft.question }
    private var section: String { draft.section }
    private var profile: Binding<AthleteProfile> { Binding { draft.profile ?? model.profile } set: { draft.profile = $0 } }

    var body: some View {
        if foodPage != nil {
            FoodFlow(foods: $draft.foods, page: $foodPage, allergies: profile.wrappedValue.allergies ?? [], past: model.pastFoods(without: draft.foods)) { draft.removeFood($0) }
        } else if let planPage {
            planPageView(planPage)
        } else if let at = profileStep {
            // Changes here stay with this race.
            ProfilePages(profile: profile, step: at, isForOneRace: true, leave: { profileStep = nil }, finish: { profileStep = nil })
        } else if step >= RaceDraft.review {
            PlanReview(draft: draft, book: preview, isChange: model.changingBook != nil, canEditRace: model.changingBook?.race.actualStart == nil,
                       back: { if model.changingBook != nil { model.cancelChange() } else { back() } },
                       edit: { reopen($0) }, editProfile: { profileStep = $0 }, done: { model.finishSetup() })
        } else { question }
    }

    @ViewBuilder private func planPageView(_ page: PlanPage) -> some View {
        let close = { planPage = nil }
        switch page {
        case .caffeine(let old, let food):
            CaffeinePage(draft: draft, pick: old, food: food, back: close) { new in
                draft.caffeine = draft.caffeine.filter { $0.id != new.id } + [new]
                planPage = nil
            } delete: {
                draft.caffeine.removeAll { $0.id == old?.id }
                planPage = nil
            }
        case .schedule(let old, let food):
            SchedulePage(draft: draft, item: old, food: food, back: close) { new in
                if let i = draft.scheduled.firstIndex(where: { $0.id == new.id }) { draft.scheduled[i] = new } else { draft.scheduled.append(new) }
                planPage = nil
            } delete: {
                draft.scheduled.removeAll { $0.id == old?.id }
                planPage = nil
            }
        }
    }

    /// The race as it would be with these answers, for looking at the plan loop by loop.
    private var preview: RaceBook? {
        guard var book = model.changingBook else { return draft.book() }
        book.apply(draft)
        return book
    }

    private var question: some View {
        let questions = draft.questions
        return SetupPage(title: title, message: message, step: reopened == nil ? (questions.firstIndex(of: step) ?? 0) + 1 : nil, steps: questions.count, back: back) {
            Group {
                switch step {
                case 1: details
                case 3: kind
                case 4: tracking
                case 5: FoodList(foods: $draft.foods, allergies: profile.wrappedValue.allergies ?? [], hasPast: !model.pastFoods(without: draft.foods).isEmpty) { foodPage = $0 }
                case 6: GoalsQuestion(draft: $draft)
                default:
                    FieldGroup {
                        BottleField(milliliters: $draft.bottle)
                        Text("This much water goes out on every \(draft.section). Carb powder and electrolytes go in it when you schedule them.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 10)
                    }
                    ScheduleQuestion(draft: draft, open: { planPage = $0 }, goToFoods: goToFoods)
                }
            }
            .focused($isTyping)
        } footer: {
            Button(action: next) {
                if isSearching { ProgressView().tint(Color(theme.onButton)) } else { Text(nextTitle) }
            }
            .buttonStyle(MainButton())
            .disabled(!draft.isAnswered(step) || isSearching)
        }
    }

    private var title: String {
        switch step {
        case 1: "Tell us about your race"
        case 3: "What kind of race?"
        case 4: "How do you want to track?"
        case 5: "What are you fueling with?"
        case 6: "How much per \(section)?"
        default: "What's on a schedule?"
        }
    }
    private var nextTitle: String {
        if closesReopened { return "Back to the plan" }
        return step == 8 ? "See my plan" : "Next"
    }
    private var message: String? {
        switch step {
        case 5: "Add everything you'll take: food, drinks, gels, electrolytes, caffeine and powders. Star your favorites."
        case 6: "Goals start with \(section) 2. You start \(section) 1 already fueled."
        case 8: "Here are the supplements you added. Schedule any you take at set times. Nothing is planned for \(section) 1."
        default: nil
        }
    }

    // MARK: Moving between questions

    private func go(to step: Int) {
        isTyping = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
            if step == 4 { draft.suggestTracking() }
            draft.step = step
        }
    }

    private func reopen(_ steps: ClosedRange<Int>) {
        reopened = steps
        draft.step = steps.lowerBound
    }

    /// From the plan review, the way back still ends at the plan.
    private func goToFoods() {
        if reopened != nil { reopened = 5...8 }
        go(to: 5)
    }

    private func back() {
        if reopened?.lowerBound == step { reopened = nil; return go(to: RaceDraft.review) }
        if let previous = draft.question(before: step) { go(to: previous) } else { isTyping = false; model.goHome() }
    }

    private func next() {
        isTyping = false
        if step == 1 { return findTown() }
        advance()
    }

    private func advance() {
        if closesReopened { reopened = nil; return go(to: RaceDraft.review) }
        go(to: draft.question(after: step))
    }

    /// True on the last reopened question. Changing the kind of race can add or remove the tracking question after it.
    private var closesReopened: Bool {
        guard let reopened else { return false }
        return draft.question(after: step) > (reopened.lowerBound == 3 ? 4 : reopened.upperBound)
    }

    private func findTown() {
        let name = draft.town.trimmingCharacters(in: .whitespacesAndNewlines)
        // Nothing to look up, already found, or the athlete chose to go on without it.
        if name.isEmpty || draft.foundTown != nil || searchFailedFor == name { return advance() }
        isSearching = true
        Task {
            let found = await TownLookup.find(name)
            isSearching = false
            guard model.draft?.question == 1, draft.town.trimmingCharacters(in: .whitespacesAndNewlines) == name else { return }
            if let found { draft.foundTown = found; advance() } else { searchFailedFor = name }
        }
    }

    // MARK: Race details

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

    @ViewBuilder private var details: some View {
        if reopened == nil, let p = draft.profile, !p.cleanName.isEmpty { stillCorrect(p) }
        FieldGroup {
        Field(label: "Race name") {
            TextField("Race name", text: $draft.name, prompt: Text("Pine Hollow Backyard").foregroundStyle(Color(theme.cardMutedInk)))
                .textInputAutocapitalization(.words).submitLabel(.done).accessibilityLabel("Race name")
        }
        RowLine()
        HStack(spacing: 10) {
            Field(label: "Date") { DatePicker("Date", selection: start, displayedComponents: .date).datePickerStyle(.compact).labelsHidden() }
            Field(label: "Start time") { DatePicker("Start time", selection: start, displayedComponents: .hourAndMinute).datePickerStyle(.compact).labelsHidden() }
        }
        .environment(\.timeZone, .gmt)
        .environment(\.calendar, Self.clock)
        RowLine()
        Field(label: "Town (for sunrise and sunset)") {
            TextField("Town", text: $draft.town, prompt: Text("Town and state").foregroundStyle(Color(theme.cardMutedInk)))
                .textInputAutocapitalization(.words).autocorrectionDisabled().submitLabel(.done).accessibilityLabel("Town")
                .onChange(of: draft.town) { draft.foundTown = nil; searchFailedFor = nil }
        }
        }
        if searchFailedFor != nil {
            Text("That town couldn't be found. Check the spelling or your signal, or tap Next to go on without it.").font(.yard(13, bold: true))
        }
    }

    private func stillCorrect(_ p: AthleteProfile) -> some View {
        let weight = p.weight.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) \(p.usesKilograms ? "kg" : "lb")" }
        let allergies = p.allergies.map { $0.isEmpty ? "No allergies" : "Allergies: \($0.formatted(.list(type: .and)))" }
        return Card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Still correct?").font(.yard(16, bold: true))
                    Text([p.cleanName, weight, allergies].compactMap { $0 }.joined(separator: ". ")).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button("Change") { isTyping = false; profileStep = 1 }.buttonStyle(CardButton()).accessibilityLabel("Change your profile for this race")
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: Kind of race

    private struct Preset: Hashable { let title: String; let meters: Double }
    private static let distances = [Preset(title: "50K", meters: 50_000), Preset(title: "50 miles", meters: 50 * 1609.344),
                                    Preset(title: "100K", meters: 100_000), Preset(title: "100 miles", meters: 100 * 1609.344)]
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    static func distanceName(_ meters: Double) -> String? { distances.first { abs($0.meters - meters) < 20 }?.title }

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
            let chosen = draft.raceDistance.flatMap { Self.distanceName($0 * draft.unit.meters) }
            let isOther = typesDistance || (draft.raceDistance != nil && chosen == nil)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Self.distances, id: \.self) { p in
                    Chip(title: p.title, isOn: !isOther && chosen == p.title) { typesDistance = false; draft.raceDistance = (p.meters / draft.unit.meters * 100).rounded() / 100 }
                }
                Chip(title: "Other", isOn: isOther) { typesDistance = true }
            }
            if isOther { NumberField(label: "Race, \(unit)", value: $draft.raceDistance) }
            NumberField(label: "Each loop, \(unit)", prompt: "Leave empty if there are no loops", value: $draft.loopDistance)
            HStack(alignment: .bottom, spacing: 10) {
                NumberField(label: "Target, hours", prompt: "Optional", value: $draft.targetHours)
                NumberField(label: "Cut-off, hours", prompt: "Optional", value: $draft.cutoffHours)
            }
            units
        case .fixedTime:
            let lengths: [Double] = [6, 12, 24, 48], isOther = typesHours || (draft.raceHours.map { !lengths.contains($0) } ?? false)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(lengths, id: \.self) { h in Chip(title: "\(Int(h)) hours", isOn: !isOther && draft.raceHours == h) { typesHours = false; draft.raceHours = h } }
                Chip(title: "Other", isOn: isOther) { typesHours = true }
            }
            if isOther { NumberField(label: "How many hours?", value: $draft.raceHours) }
            NumberField(label: "How far is each loop? (\(unit))", value: $draft.loopDistance)
            units
        case .backyard:
            Card {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\((draft.loopDistance ?? 0).formatted(.number.precision(.fractionLength(0...2)))) \(unit), every hour").font(.yard(16, bold: true))
                        Text("Finish each loop within the hour to stay in.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                    if !changesBackyardLoop { Button("Change") { changesBackyardLoop = true }.buttonStyle(CardButton()).accessibilityLabel("Change the loop distance") }
                }
                .padding(.vertical, 6)
            }
            if changesBackyardLoop {
                NumberField(label: "How far is each loop? (\(unit))", value: $draft.loopDistance)
                units
            }
            reminder
        }
    }

    private var units: some View {
        Segments(options: [("Miles", DistanceUnit.miles), ("Kilometers", .kilometers)], selection: Binding { draft.unit } set: { isTyping = false; draft.use($0) })
    }

    // MARK: Tracking

    /// The Settings tab can change it during the race.
    private var reminder: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Remind me if nothing is logged for").font(.yard(16, bold: true)).padding(.top, 8)
            Segments(options: reminderChoices, selection: $draft.reminderAfter)
        }
    }

    @ViewBuilder private var tracking: some View {
        VStack(spacing: 8) {
            if draft.hasLoops || draft.tracking == .loop { choice("By loop", "Log each time the athlete finishes a loop", "arrow.clockwise", .loop) }
            choice("By aid station", "Log at each stop on the course", "mappin.and.ellipse", .aidStation)
            choice("Every hour", "Log by the clock, wherever the athlete is", "timer", .time(hours: 1))
            choice("Just one total", "Keep a running total, with no sections", "sum", .noSplit)
        }
        reminder
    }

    private func choice(_ title: String, _ detail: String, _ icon: String, _ value: Tracking) -> some View {
        let isOn = draft.tracking == value
        return Button { draft.tracking = value } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).frame(width: 42, height: 42)
                    .foregroundStyle(Color(theme.cardInk))
                    .background(Color(theme.card), in: .rect(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.yard(16, bold: true))
                    Text(detail).font(.yard(13))
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(12).foregroundStyle(Color(isOn ? theme.onChosen : theme.onChoice))
            .background(ButtonShape(isOn: isOn))
        }
        .buttonStyle(StillButton()).accessibilityElement(children: .combine).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

let reminderChoices: [(String, TimeInterval?)] = [("Off", nil), ("45 min", 2700), ("1 hour", 3600), ("2 hours", 7200)]

/// "50K", "31 miles" or similar.
func raceDistanceName(_ meters: Double, _ unit: DistanceUnit) -> String {
    Questions.distanceName(meters) ?? "\((meters / unit.meters).formatted(.number.precision(.fractionLength(0...2)))) \(unit == .miles ? "miles" : "km")"
}
