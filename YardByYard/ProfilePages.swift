import SwiftUI
import YardCore

/// The athlete's own profile, opened from Home or before the first race.
struct ProfileView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ProfilePages(profile: Binding { model.profile } set: { model.profile = $0 }, step: 1, isForOneRace: false,
                     leave: { model.goHome() }, finish: { model.finishProfile() })
    }
}

/// Five short pages. Everything on the first page has to be answered, and allergies.
struct ProfilePages: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Binding var profile: AthleteProfile
    @State var step: Int
    let isForOneRace: Bool
    let leave: () -> Void
    let finish: () -> Void
    @State private var foodPage: FoodPage?
    @FocusState private var isTyping: Bool

    private static let titles = ["About you", "Allergies and diet", "Health", "Stomach and caffeine", "Favorites"]

    var body: some View {
        if foodPage != nil {
            FoodFlow(foods: $profile.favorites, page: $foodPage, allergies: profile.allergies ?? [], past: []) { id in profile.favorites.removeAll { $0.id == id } }
        } else {
            SetupPage(title: Self.titles[step - 1], message: message, step: step, steps: AthleteProfile.steps, back: { if step > 1 { go(step - 1) } else { leave() } }) {
                Group {
                    switch step {
                    case 1: about
                    case 2: allergies
                    case 3: health
                    case 4: stomach
                    default: favorites
                    }
                }
                .focused($isTyping)
                // A fresh page each time, so a box never carries text over from the one before.
                .id(step)
            } footer: {
                HStack(spacing: 10) {
                    if isForOneRace, step < AthleteProfile.steps { Button("Save", action: finish).buttonStyle(MainButton()) }
                    Button(step < AthleteProfile.steps ? "Next" : isForOneRace ? "Save" : "Done") { if step < AthleteProfile.steps { go(step + 1) } else { finish() } }.buttonStyle(MainButton())
                }
                .disabled(!profile.isAnswered(step))
            }
        }
    }

    private func go(_ new: Int) { isTyping = false; step = new }

    private var message: String? {
        if step == 1 { return isForOneRace ? "Changes here are for this race only." : "You fill this in once, and every race uses it." }
        if step == 2 { return "Choose None if you have none, so the app knows you've answered." }
        return step == 5 ? "These will already be in the food list for each new race." : "Skip anything you'd rather not answer."
    }

    @ViewBuilder private var about: some View {
        FieldGroup {
        Field(label: "Name") {
            TextField("Name", text: $profile.name, prompt: Text("Alex").foregroundStyle(Color(theme.cardMutedInk)))
                .textInputAutocapitalization(.words).textContentType(.givenName).submitLabel(.done).accessibilityLabel("Name")
        }
        RowLine()
        BirthdayButtons(date: $profile.birthday)
        RowLine()
        HStack(alignment: .bottom, spacing: 8) {
            NumberField(label: "Body weight", prompt: "Required", value: $profile.weight)
            HStack(spacing: 8) {
                Chip(title: "lb", isOn: !profile.usesKilograms, minHeight: 52) { profile.usesKilograms = false }.accessibilityLabel("Pounds")
                Chip(title: "kg", isOn: profile.usesKilograms, minHeight: 52) { profile.usesKilograms = true }.accessibilityLabel("Kilograms")
            }
            .frame(width: 136).padding(.bottom, 8)
        }
        }
        if !profile.isWeightValid { Text("Check the weight.").font(.yard(16, bold: true)) }
        if !missing.isEmpty { Text("Still needed: \(missing.formatted(.list(type: .and))).").font(.yard(16, bold: true)).padding(.top, 4) }
    }

    /// Why Next can't be tapped yet.
    private var missing: [String] {
        [profile.cleanName.isEmpty ? "name" : nil, profile.birthday == nil ? "date of birth" : nil, profile.weightKg == nil ? "body weight" : nil].compactMap { $0 }
    }

    @ViewBuilder private var allergies: some View {
        ChoiceList(label: "Food allergies", options: AllergyCheck.common, addPrompt: "Another allergy", selection: $profile.allergies)
        ChoiceList(label: "Dietary restrictions", options: ["Vegetarian", "Vegan", "Gluten free", "Dairy free", "Kosher", "Halal"], addPrompt: "Another restriction", selection: $profile.diet)
            .padding(.top, 10)
    }

    @ViewBuilder private var health: some View {
        ChoiceList(label: "Conditions that affect fluid, salt or caffeine", options: ["High blood pressure", "Heart condition", "Kidney condition", "Diabetes", "Asthma", "Pregnant"],
                   addPrompt: "Another condition", selection: $profile.conditions)
        ChoiceList(label: "Medications that affect fluid, salt or caffeine", options: ["Blood pressure medicine", "Water pills", "Stimulants", "Antidepressants"],
                   addPrompt: "Another medication", selection: $profile.medications).padding(.top, 10)
    }

    @ViewBuilder private var stomach: some View {
        ChoiceList(label: "Past trouble in races", options: ["Nausea", "Vomiting", "Cramps", "Diarrhea", "Bloating", "Heartburn"], addPrompt: "Something else", selection: $profile.stomach)
        Text("Usual caffeine, such as coffees").font(.yard(16, bold: true)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
        HStack(spacing: 8) {
            ForEach(AthleteProfile.CaffeineHabit.allCases, id: \.self) { h in Chip(title: h.rawValue, isOn: profile.caffeineHabit == h) { profile.caffeineHabit = profile.caffeineHabit == h ? nil : h } }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("Usual caffeine")
        ChoiceList(label: "How caffeine affects you", options: ["Jittery", "Upset stomach", "Racing heart", "Trouble sleeping"], addPrompt: "Something else", selection: $profile.caffeineReactions)
            .padding(.top, 10)
    }

    @ViewBuilder private var favorites: some View {
        Text("When a race starts, do you want salty or sweet?").font(.yard(16, bold: true))
        HStack(spacing: 8) {
            ForEach(AthleteProfile.Craving.allCases, id: \.self) { c in Chip(title: c.rawValue, isOn: profile.craving == c) { profile.craving = profile.craving == c ? nil : c } }
        }
        FoodList(foods: Binding { profile.favorites } set: { new in
            // Everything here is a favorite, so races suggest it more often.
            profile.favorites = new.map { food in var f = food; f.isFavorite = f.canSuggest; return f }
        }, allergies: profile.allergies ?? [], hasStars: false) { foodPage = $0 }
    }
}

/// Month, day and year in a row. Nothing is filled in for the athlete, so a guess is never saved as the answer.
private struct BirthdayButtons: View {
    @Environment(\.theme) private var theme
    @Binding var date: Date?
    @State private var month: Int?
    @State private var day: Int?
    @State private var year: Int?

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = .current
        return c
    }()

    var body: some View {
        let months = Self.calendar.monthSymbols, thisYear = Self.calendar.component(.year, from: .now)
        Field(label: "Date of birth") {
            HStack(spacing: 8) {
                part("Month", $month, Array(1...12), short: { Self.calendar.shortMonthSymbols[$0 - 1] }) { months[$0 - 1] }
                part("Day", $day, Array(1...daysInMonth), short: { String($0) }) { String($0) }
                part("Year", $year, Array((thisYear - 100...thisYear - 10).reversed()), short: { String($0) }) { String($0) }
            }
            .padding(.vertical, 6)
        }
        .onAppear {
            guard let date else { return }
            let saved = Self.calendar.dateComponents([.year, .month, .day], from: date)
            month = saved.month; day = saved.day; year = saved.year
        }
        .onChange(of: [month, day, year]) { save() }
    }

    private func part(_ name: String, _ value: Binding<Int?>, _ options: [Int], short: @escaping (Int) -> String, long: @escaping (Int) -> String) -> some View {
        let picked = value.wrappedValue
        return Menu {
            Picker(name, selection: value) { ForEach(options, id: \.self) { Text(long($0)).tag(Optional($0)) } }
        } label: {
            HStack(spacing: 6) {
                Text(picked.map(short) ?? name).font(.yard(13, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Color(theme.onChoice))
            .background(ButtonShape())
        }
        .accessibilityLabel(name).accessibilityValue(picked.map(long) ?? "Not chosen")
    }

    /// February has 29 until a year is chosen.
    private var daysInMonth: Int {
        guard let month, let first = Self.calendar.date(from: DateComponents(year: year ?? 2000, month: month)) else { return 31 }
        return Self.calendar.range(of: .day, in: .month, for: first)?.count ?? 31
    }

    private func save() {
        // Asks again instead of quietly moving February 30 to another day.
        if let chosen = day, chosen > daysInMonth { day = nil }
        guard let month, let day, let year else { date = nil; return }
        date = Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }
}
