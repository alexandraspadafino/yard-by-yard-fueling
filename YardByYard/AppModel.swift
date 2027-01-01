import AuthenticationServices
import Foundation
import Observation
import YardCore

/// Everything the app remembers, kept in one file on the phone.
@Observable
final class AppModel {
    private struct Saved: Codable, Equatable {
        var draft: RaceDraft?
        var books: [RaceBook] = []
        // Optional, so files saved before these existed still open.
        /// The setup answers behind each race, for changing its plan later.
        var setups: [UUID: RaceDraft]?
        /// The race whose plan is being changed.
        var changing: UUID?
        /// The loop whose "Athlete is in" page is open for each race, so closing the app doesn't lose it.
        var stops: [UUID: Int]?
        /// Tells this phone's changes apart from others' when they sync.
        var device: String?
        var colors: ColorChoice?
        var profile: AthleteProfile?
        /// nil until the person signs in or chooses to go on without an account.
        var account: Account?
        var fluidUnit: FluidUnit?
    }

    struct Account: Codable, Equatable {
        /// Apple's ID for this person in this app. nil when they went on without an account.
        var appleID: String?
        var name: String?
        var isApple: Bool { appleID != nil }
    }

    enum Screen { case home, profile, account, setup, race, races }
    private(set) var screen = Screen.home
    /// The profile page was opened from "I'm racing", so setup comes next.
    private(set) var profileLeadsToSetup = false

    private var saved = Saved() { didSet { if saved != oldValue { save(); planReminders() } } }
    var saveFailed = false
    var loadFailed = false

    let reminders = Reminders()

    /// Called after every change, and whenever the app opens.
    func planReminders() {
        guard var book = goingBook else { return reminders.plan([], closing: nil, for: "") }
        #if DEBUG
        if CommandLine.arguments.contains("-quickReminder"), book.race.reminderAfter != nil { book.race.reminderAfter = 10 }
        #endif
        reminders.plan(book.reminders(after: .now), closing: book.closingAlert(after: .now).map { Reminders.Closing(at: $0, loop: book.log.currentLoop) }, for: book.race.name)
    }

    func setReminder(_ after: TimeInterval?, in book: RaceBook) {
        var next = saved
        next.setups?[book.id]?.reminderAfter = after
        if let i = next.books.firstIndex(where: { $0.id == book.id }) { next.books[i].race.reminderAfter = after }
        saved = next
        if after != nil { Task { await reminders.ask() } }
    }

    var draft: RaceDraft? {
        get { saved.draft }
        set { saved.draft = newValue }
    }
    var books: [RaceBook] { saved.books }
    /// The race being changed, or nil while setting up a new one.
    var changingBook: RaceBook? { saved.changing.flatMap { id in saved.books.first { $0.id == id } } }
    /// The finished race being looked at.
    private var summaryID: UUID?
    private var goingBook: RaceBook? { saved.books.last { !$0.hasEnded && saved.setups?[$0.id] != nil } }
    var hasRaceGoing: Bool { goingBook != nil }
    /// Set up or under way.
    var goingName: String? { goingBook?.race.name }
    var finishedBooks: [RaceBook] { saved.books.filter(\.hasEnded).sorted { $0.race.start > $1.race.start } }
    /// True once the race has started, until it ends.
    var isRacing: Bool { goingBook?.race.actualStart != nil }
    /// A finished race someone opened, or else the race that's set up or under way.
    var shownBook: RaceBook? { summaryID.flatMap { id in saved.books.first { $0.id == id && $0.hasEnded } } ?? goingBook }

    var fluidUnit: FluidUnit {
        get { saved.fluidUnit ?? .ounces }
        set { FluidUnit.current = newValue; saved.fluidUnit = newValue }
    }

    // MARK: The athlete and the account

    var profile: AthleteProfile {
        get { saved.profile ?? AthleteProfile() }
        set { saved.profile = newValue }
    }
    var account: Account? { saved.account }
    /// Never during a race, whatever happened to the account.
    var needsSignIn: Bool { saved.account == nil && !isRacing }

    func signIn(appleID: String, name: String?) {
        // Apple gives the name only the first time.
        saved.account = Account(appleID: appleID, name: name ?? saved.account?.name)
        if let name, profile.cleanName.isEmpty { profile.name = name }
    }
    func continueWithoutAccount() { saved.account = Account() }
    func signOut() { saved.account = nil; screen = .home }
    /// Everything the app keeps is on this phone, so deleting the account deletes all of it.
    func deleteAccount() {
        saved = Saved()
        FluidUnit.current = .ounces
        summaryID = nil
        screen = .home
    }

    /// Signs out if the person stopped using their Apple Account with this app. No answer, such as with no signal, changes nothing.
    @MainActor func checkAppleAccount() async {
        guard !isRacing, let id = saved.account?.appleID else { return }
        if (try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: id)) == .revoked, !isRacing { signOut() }
    }

    /// What to call the athlete in a race.
    func athleteName(in book: RaceBook) -> String? {
        let name = saved.setups?[book.id]?.profile?.cleanName ?? profile.cleanName
        return name.isEmpty ? nil : name
    }
    func allergies(in book: RaceBook) -> [String] { (saved.setups?[book.id]?.profile ?? profile).allergies ?? [] }

    /// Foods from every race before, newest first, leaving out names already in the list.
    func pastFoods(without foods: [Food]) -> [Food] {
        var seen = Set(foods.map { $0.name.lowercased() })
        return saved.books.reversed().flatMap { saved.setups?[$0.id]?.foods ?? [] }.filter { seen.insert($0.name.lowercased()).inserted }
    }

    // MARK: Getting around

    func goHome() { screen = .home }
    func open(_ new: Screen) { if new == .profile { profileLeadsToSetup = false }; screen = new }

    /// The large button on Home: a new race, or the one already begun.
    func race() {
        if draft == nil, goingBook != nil { screen = .race } else { newRace() }
    }
    func newRace() {
        if profile.isReady || changingBook != nil { startSetup() } else { profileLeadsToSetup = true; screen = .profile }
    }
    func finishProfile() {
        profile.isDone = true
        if profileLeadsToSetup { startSetup() } else { screen = .home }
    }

    var colors: ColorChoice {
        get { saved.colors ?? .sun }
        set { saved.colors = newValue }
    }

    /// Where the sun is, for every screen: the Colors setting first, then the phone's own clock.
    func sky(at now: Date) -> SunClock {
        switch colors {
        case .day: return .midday
        case .night: return .midnight
        case .sun:
            #if DEBUG
            // Lets tests look at any time of day.
            if CommandLine.arguments.contains("-atNight") { return .midnight }
            if CommandLine.arguments.contains("-atDay") { return .midday }
            if CommandLine.arguments.contains("-atSunrise") { return .sunrise }
            if CommandLine.arguments.contains("-atDusk") { return SunClock(minutes: 339, halfDay: 322) }
            #endif
            return SunClock(at: now, timeZone: .current)
        }
    }

    private let file: URL

    init() {
        let folder = URL.applicationSupportDirectory
        file = folder.appending(path: "races.json")
        #if DEBUG
        if CommandLine.arguments.contains("-startFresh") { try? FileManager.default.removeItem(at: file) }
        #endif
        #if DEBUG
        // Tests that begin further in have an athlete already.
        if CommandLine.arguments.contains(where: { $0.hasPrefix("-startAt") }) {
            var alex = AthleteProfile()
            alex.name = "Alex"; alex.weight = 150; alex.birthday = Date(timeIntervalSince1970: 500_000_000); alex.allergies = ["Peanuts"]; alex.isDone = true
            saved.profile = alex
            saved.account = Account()
        }
        // Lets tests begin at the Foods question.
        if CommandLine.arguments.contains("-startAtFoods") {
            startSetup()
            draft?.name = "Pine Hollow Backyard"
            draft?.choose(.backyard)
            draft?.tracking = .loop
            draft?.step = 5
            return
        }
        if CommandLine.arguments.contains("-startAtGoals") || CommandLine.arguments.contains("-startAtCaffeine") || CommandLine.arguments.contains("-startAtRace") {
            startSetup()
            draft?.name = "Pine Hollow Backyard"
            draft?.choose(.backyard)
            draft?.tracking = .loop
            draft?.foods = [("BPN Go Gel", 24, 110, true), ("Rice Krispies Treat", 17, 105, false), ("Fruit snacks", 19, 35, false), ("Pretzel bag", 23, 320, false), ("Banana", 27, 1, false)]
                .map { Food(name: $0.0, label: NutritionLabel([.carbs: $0.1, .sodium: $0.2, .caffeine: 0]), isFavorite: $0.3) }
            draft?.step = 6
            if !CommandLine.arguments.contains("-startAtGoals") {
                draft?.foods += [Food(name: "Caffeine gel", serving: "1 gel", label: NutritionLabel([.carbs: 25, .sodium: 60, .caffeine: 35])),
                                 Food(name: "Sodium pill", serving: "1 pill", label: NutritionLabel([.sodium: 200]), canSuggest: false),
                                 Food(name: "Carb powder", serving: "1 scoop", label: NutritionLabel([.carbs: 25]), canSuggest: false)]
                draft?.carbGoal = 75
                draft?.sodiumGoal = 500
                draft?.bottle = FluidUnit.millilitersPerOunce * 16
                draft?.step = 8
            }
            if CommandLine.arguments.contains("-startAtRace"), let foods = draft?.foods {
                if CommandLine.arguments.contains("-trail") { draft?.choose(.distance); draft?.tracking = .loop; draft?.raceDistance = 50; draft?.loopDistance = 5 }
                if CommandLine.arguments.contains("-byTime") { draft?.tracking = .time(hours: 1) }
                draft?.scheduled = [ScheduledItem(foodID: foods[6].id, amount: .servings(1), frequency: .everyLoops(2, startingLoop: 2), place: .atStop),
                                    ScheduledItem(foodID: foods[7].id, amount: .servings(1), frequency: .everyLoops(2, startingLoop: 2), place: .carried)]
                finishSetup()
                change(books[0]) { $0.start(at: .now.addingTimeInterval(CommandLine.arguments.contains("-byTime") ? -4000 : -3000)) }
                // As much in one loop as anyone is likely to plan, to see that the Race page still fits.
                if CommandLine.arguments.contains("-fullLoop") {
                    change(books[0]) { book in
                        let extra = [Food(name: "Electrolyte mix", serving: "1 stick", label: NutritionLabel([.sodium: 100]), canSuggest: false),
                                     Food(name: "Magnesium capsule", serving: "1 capsule", label: NutritionLabel([.magnesium: 100]), canSuggest: false),
                                     Food(name: "Ginger chew", serving: "1 chew", label: NutritionLabel([.carbs: 3]), canSuggest: false)]
                        for f in extra { book.foods[f.id] = f; book.plan.scheduled.append(ScheduledItem(foodID: f.id, amount: .servings(1), frequency: .everyLoops(1, startingLoop: 2), place: .carried)) }
                        for i in book.plan.targets.indices { book.plan.targets[i].goal.fluids = 600 }
                        book.plan.caffeine = [CaffeineTime(at: .now.addingTimeInterval(7200), foodID: foods[5].id, servings: 1)]
                    }
                }
                // A day-long race, to see the log at its real length.
                if CommandLine.arguments.contains("-longRace") {
                    change(books[0]) { book in
                        let start = Date.now.addingTimeInterval(-26 * 3600 - 600)
                        book.race.actualStart = start
                        for loop in 1...26 {
                            let at = start.addingTimeInterval(Double(loop) * 3600 - 400)
                            book.log.athleteIsIn(from: loop, at: at, device: "test")
                            book.logTogether([foods[loop % 3].id: 1, foods[3 + loop % 3].id: Double(1 + loop % 3), foods[6].id: Double(loop % 2 * 4)].filter { $0.value > 0 },
                                                 loop: loop + 1, by: "Sam", device: "test", at: at.addingTimeInterval(20))
                        }
                    }
                }
            }
            return
        }
        #endif
        defer { FluidUnit.current = saved.fluidUnit ?? .ounces; if isRacing { screen = .race } }
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            saved = try JSONDecoder().decode(Saved.self, from: Data(contentsOf: file))
            sortSupplements()
        } catch {
            // Never overwrite a race that couldn't be read.
            loadFailed = true
            try? FileManager.default.moveItem(at: file, to: folder.appending(path: "races-unreadable-\(UUID().uuidString).json"))
        }
    }

    /// Electrolytes and carb powder that were added as food before the app told them apart.
    private func sortSupplements() {
        func sorted(_ foods: [Food]) -> [Food] { foods.map { var f = $0; f.sortByName(); return f } }
        if let foods = saved.draft?.foods { saved.draft?.foods = sorted(foods) }
        if let foods = saved.profile?.favorites { saved.profile?.favorites = sorted(foods) }
        for i in saved.books.indices { saved.books[i].foods = saved.books[i].foods.mapValues { sorted([$0])[0] } }
        for id in (saved.setups ?? [:]).keys { if let foods = saved.setups?[id]?.foods { saved.setups?[id]?.foods = sorted(foods) } }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            // Encrypted by iOS, but still writable when the phone locks mid-race.
            try JSONEncoder().encode(saved).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            saveFailed = true
        }
    }

    func startSetup() {
        screen = .setup
        if draft != nil {
            // Begun in an older version, before profiles.
            if draft?.profile == nil, changingBook == nil { draft?.profile = profile }
            return
        }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
        var start = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: tomorrow)
        start.hour = 7
        start.minute = 0
        var new = RaceDraft(start: start)
        new.profile = profile
        new.foods = profile.favorites
        if let last = saved.books.reversed().lazy.compactMap({ self.saved.setups?[$0.id] }).first {
            (new.carbGoal, new.sodiumGoal, new.fluidGoal) = (last.carbGoal, last.sodiumGoal, last.fluidGoal)
        }
        draft = new
    }

    /// "Looks right", or "Save changes" for a race that's already set up.
    func finishSetup() {
        guard let draft else { return }
        var next = saved
        let id: UUID
        if let i = next.books.firstIndex(where: { $0.id == next.changing }) {
            next.books[i].apply(draft)
            id = next.books[i].id
        } else {
            guard let book = draft.book() else { return }
            next.books.append(book)
            id = book.id
        }
        next.setups = (next.setups ?? [:]).merging([id: draft]) { $1 }
        next.draft = nil
        next.changing = nil
        saved = next
        screen = .race
    }

    func changePlan(of book: RaceBook) {
        guard draft == nil, var setup = saved.setups?[book.id] else { return }
        setup.step = RaceDraft.review
        screen = .setup
        var next = saved
        next.draft = setup
        next.changing = book.id
        saved = next
    }

    func cancelChange() {
        var next = saved
        next.draft = nil
        next.changing = nil
        saved = next
        screen = .race
    }

    func change(_ book: RaceBook, _ edit: (inout RaceBook) -> Void) {
        guard let i = saved.books.firstIndex(where: { $0.id == book.id }) else { return }
        edit(&saved.books[i])
    }

    // MARK: Finishing

    func end(_ book: RaceBook, at date: Date, meters: Double?) -> Bool {
        var ok = false
        change(book) { ok = $0.end(at: date, meters: meters, now: .now) }
        if ok { closeStop(book); summaryID = book.id; screen = .race }
        return ok
    }
    func reopen(_ book: RaceBook) { change(book) { $0.reopen() }; summaryID = nil; screen = .race }
    func openSummary(_ book: RaceBook) { summaryID = book.id; screen = .race }
    func closeSummary() { summaryID = nil; screen = .races }

    /// Finished races whose connect step was passed, so the Analyzing step shows. Kept in memory only.
    private(set) var analysisStarted: Set<UUID> = []
    func startAnalysis(_ book: RaceBook) { analysisStarted.insert(book.id) }

    #if DEBUG
    /// Launch argument "-testRace": a made-up finished race with its summary open. An account is added so nothing asks to sign in.
    func openTestRaceAtLaunch() {
        if saved.account == nil { saved.account = Account() }
        createTestRace()
    }

    /// Replaces the last test race with a fresh one of made-up records, and opens its summary.
    func createTestRace() {
        let book = TestRace.make()
        var next = saved
        next.books.removeAll { $0.race.name == TestRace.name }
        next.books.append(book)
        saved = next
        openSummary(book)
    }
    #endif

    // MARK: Foods during the race

    func foods(of book: RaceBook) -> [Food] { saved.setups?[book.id]?.foods ?? [] }

    func setFoods(_ foods: [Food], of book: RaceBook) {
        guard var setup = saved.setups?[book.id] else { return }
        let kept = Set(foods.map(\.id))
        for old in setup.foods where !kept.contains(old.id) { setup.removeFood(old.id) }
        setup.foods = foods
        var next = saved
        next.setups?[book.id] = setup
        if let i = next.books.firstIndex(where: { $0.id == book.id }) { next.books[i].apply(setup) }
        saved = next
    }

    /// Changes the goals from a loop on. Earlier loops keep their goals, and the log is never touched.
    func changeGoal(_ goal: LoopGoal, fromLoop loop: Int, of book: RaceBook) {
        guard var setup = saved.setups?[book.id] else { return }
        setup.raceGoalChanges = (setup.raceGoalChanges ?? []).filter { $0.startingLoop < loop } + [LoopTarget(startingLoop: loop, goal: goal)]
        if let later = setup.laterTarget, later.startingLoop >= loop { setup.laterTarget = nil }
        var next = saved
        next.setups?[book.id] = setup
        if let i = next.books.firstIndex(where: { $0.id == book.id }) { next.books[i].apply(setup) }
        saved = next
    }

    // MARK: Logging

    func correct(_ entry: Entry, to amount: Double, in book: RaceBook) {
        let device = device
        change(book) { $0.log.correct(entry.id, amount: amount, device: device) }
    }

    func deleteEntry(_ entry: Entry, in book: RaceBook) {
        let device = device
        change(book) { $0.log.delete(entry.id, device: device) }
    }

    private var device: String {
        if let device = saved.device { return device }
        let new = UUID().uuidString
        saved.device = new
        return new
    }
    /// Everything on this phone is logged under one name until crew sharing exists.
    private var person: String { saved.account?.name ?? (profile.cleanName.isEmpty ? "Athlete" : profile.cleanName) }

    func openStop(_ book: RaceBook) -> Int? { saved.stops?[book.id] }
    func openStop(_ book: RaceBook, loop: Int) { saved.stops = (saved.stops ?? [:]).merging([book.id: loop]) { $1 } }
    func closeStop(_ book: RaceBook) { saved.stops?[book.id] = nil }

    func athleteIsIn(_ book: RaceBook, from loop: Int) {
        let device = device
        var isIn = false
        change(book) { isIn = $0.log.athleteIsIn(from: loop, at: .now, device: device) }
        if isIn { openStop(book, loop: loop + 1) }
    }

    func athleteIsOut(_ book: RaceBook, after loop: Int) {
        let device = device
        change(book) { $0.log.athleteIsOut(after: loop, at: .now, device: device) }
    }

    func undoDeparture(_ book: RaceBook, after loop: Int) {
        let device = device
        change(book) { $0.log.undoDeparture(after: loop, device: device) }
    }

    func fixTimes(_ book: RaceBook, loop: Int, cameIn: Date, wentOut: Date?) -> Bool {
        let device = device
        var ok = false
        change(book) { ok = $0.fixTimes(ofLoop: loop, cameIn: cameIn, wentOut: wentOut, device: device, now: .now) }
        return ok
    }

    func undoArrival(_ book: RaceBook, into loop: Int) {
        let device = device
        change(book) { $0.log.undoArrival(from: loop - 1, device: device) }
        closeStop(book)
    }

    func log(_ amounts: [UUID: Double], typed: String = "", in book: RaceBook, loop: Int) {
        let device = device
        var amounts = amounts
        if !typed.isEmpty {
            let food = book.food(named: typed)
            if book.foods[food.id] == nil {
                change(book) { $0.foods[food.id] = food }
                saved.setups?[book.id]?.foods.append(food)
            }
            amounts[food.id, default: 0] += 1
        }
        let person = person
        change(book) { $0.logTogether(amounts, loop: loop, by: person, device: device, at: .now) }
    }

    func logWater(_ shown: Double, in book: RaceBook, loop: Int) {
        let device = device, person = person
        change(book) { $0.logWater(milliliters: FluidUnit.current.milliliters(shown), loop: loop, by: person, device: device, at: .now) }
    }

    func logBottle(_ mixed: [UUID: Double], milliliters: Double, in book: RaceBook, loop: Int) {
        let device = device, person = person
        change(book) { $0.logBottle(mixed, milliliters: milliliters, loop: loop, by: person, device: device, at: .now) }
    }

    /// Kept for every loop after this one, and in the setup answers so changing the plan doesn't undo it.
    func setBottle(_ milliliters: Double?, of book: RaceBook) {
        saved.setups?[book.id]?.bottle = milliliters
        change(book) { $0.plan.bottle = milliliters.flatMap { $0 > 0 ? $0 : nil } }
    }

    func toggle(_ feeling: Feeling, in book: RaceBook, loop: Int) {
        let device = device, person = person
        change(book) { $0.toggle(feeling, inLoop: loop, by: person, device: device, at: .now) }
    }

    func setPeed(_ peed: Bool?, in book: RaceBook, loop: Int) {
        let device = device
        change(book) { $0.log.setPeed(peed, inLoop: loop, device: device, at: .now) }
    }

    func undoLast(in book: RaceBook, loop: Int) {
        let device = device
        change(book) { $0.undoLast(inLoop: loop, device: device) }
    }

    func addNote(_ text: String, _ feelings: [Feeling], in book: RaceBook, loop: Int) {
        let device = device, person = person
        change(book) { $0.log.addNote(text, feelings: feelings, loop: loop, by: person, device: device, at: .now) }
    }

    func removeNote(_ id: UUID, in book: RaceBook) {
        let device = device
        change(book) { $0.log.deleteNote(id, device: device) }
    }

    func delete(_ book: RaceBook) {
        var next = saved
        next.stops?[book.id] = nil
        next.books.removeAll { $0.id == book.id }
        next.setups?[book.id] = nil
        saved = next
        if summaryID == book.id { summaryID = nil }
        screen = finishedBooks.isEmpty ? .home : .races
    }
}
