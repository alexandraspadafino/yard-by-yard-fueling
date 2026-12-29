import Foundation

/// About the athlete, filled in once and used for every race. A race keeps its own copy, which can be changed for that race only.
/// A list that is nil hasn't been answered. An empty list means "None", and the two are never mixed up.
public struct AthleteProfile: Codable, Equatable, Sendable {
    public enum Craving: String, Codable, CaseIterable, Sendable { case salty = "Salty", sweet = "Sweet", neither = "Neither" }
    public enum CaffeineHabit: String, Codable, CaseIterable, Sendable { case none = "None", some = "1 or 2 a day", lots = "3 or more a day" }

    public var name = ""
    public var birthday: Date?
    public var weightKg: Double?
    public var usesKilograms = false
    public var allergies: [String]?
    public var diet: [String]?
    public var conditions: [String]?
    public var medications: [String]?
    public var stomach: [String]?
    public var caffeineHabit: CaffeineHabit?
    public var caffeineReactions: [String]?
    public var craving: Craving?
    /// Already in the food list of each new race.
    public var favorites: [Food] = []
    /// True once the athlete has been through every page.
    public var isDone = false

    public static let steps = 5

    public init() {}

    public var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Everything about the athlete has to be answered, and the allergies, because the app suggests foods.
    public func isAnswered(_ step: Int) -> Bool {
        switch step {
        case 1: !cleanName.isEmpty && birthday != nil && weightKg != nil && isWeightValid
        case 2: allergies != nil
        default: true
        }
    }
    public var isReady: Bool { isDone && (1...Self.steps).allSatisfy(isAnswered) }

    public var isWeightValid: Bool { weightKg.map { (20...300).contains($0) } ?? true }

    /// In the unit the athlete picked.
    public var weight: Double? {
        get { weightKg.map { usesKilograms ? $0 : $0 / Self.kilogramsPerPound }.map { ($0 * 10).rounded() / 10 } }
        set { weightKg = newValue.map { usesKilograms ? $0 : $0 * Self.kilogramsPerPound } }
    }
    private static let kilogramsPerPound = 0.45359237

    /// What was skipped and the page it's on, for the plan review.
    public var skipped: [(title: String, step: Int)] {
        var out: [(String, Int)] = []
        if birthday == nil { out.append(("Date of birth", 1)) }
        if weightKg == nil { out.append(("Body weight", 1)) }
        if allergies == nil { out.append(("Allergies: not answered", 2)) }
        if diet == nil { out.append(("Dietary restrictions", 2)) }
        if conditions == nil { out.append(("Medical conditions", 3)) }
        if medications == nil { out.append(("Medications", 3)) }
        if stomach == nil { out.append(("Stomach history", 4)) }
        if caffeineHabit == nil { out.append(("Usual caffeine", 4)) }
        if craving == nil { out.append(("Salty or sweet", 5)) }
        return out
    }

    /// The app can't tell what matters medically, so any condition or medication brings up the reminder to ask a doctor.
    public var shouldAskDoctorAboutCaffeine: Bool { !(conditions ?? []).isEmpty || !(medications ?? []).isEmpty }
}

/// Spots foods whose name matches an allergy. It works from the name alone, so it misses things and must never be shown as "safe".
public enum AllergyCheck {
    public static let common = ["Peanuts", "Tree nuts", "Milk", "Eggs", "Soy", "Wheat or gluten", "Fish", "Shellfish", "Sesame"]

    private static let words: [String: [String]] = [
        "Peanuts": ["peanut", "pb&j", "pbj", "satay"],
        "Tree nuts": ["nut", "almond", "cashew", "walnut", "pecan", "pistachio", "hazelnut", "macadamia", "praline", "marzipan", "nutella"],
        "Milk": ["milk", "cheese", "yogurt", "yoghurt", "butter", "cream", "whey", "casein", "latte", "chocolate", "quesadilla", "pizza", "pudding", "custard"],
        "Eggs": ["egg", "mayo", "omelet", "omelette", "custard", "meringue", "quiche"],
        "Soy": ["soy", "tofu", "edamame", "miso", "tempeh", "ramen"],
        "Wheat or gluten": ["wheat", "gluten", "bread", "pretzel", "cracker", "cookie", "tortilla", "pasta", "noodle", "ramen", "bagel", "waffle", "toast",
                            "sandwich", "pizza", "quesadilla", "burrito", "cake", "pancake", "muffin", "wrap", "barley", "beer", "bun"],
        "Fish": ["fish", "salmon", "tuna", "anchovy", "sardine", "cod"],
        "Shellfish": ["shellfish", "shrimp", "crab", "lobster", "prawn", "oyster", "clam", "mussel"],
        "Sesame": ["sesame", "tahini", "hummus", "halva"]]

    /// The athlete's allergies that this food's name points to.
    public static func matches(_ food: String, allergies: [String]) -> [String] {
        let parts = tokens(food)
        return allergies.filter { allergy in
            (words[allergy] ?? [allergy]).contains { word in
                let wanted = tokens(word)
                guard let first = wanted.first else { return false }
                // Whole words, so "nut" doesn't match "minute", but "nuts" and "walnuts" do.
                if wanted.count == 1 { return parts.contains { same($0, first) } }
                return parts.indices.contains { i in i + wanted.count <= parts.count && zip(parts[i...], wanted).allSatisfy(same) }
            }
        }
    }

    private static func same(_ a: String, _ b: String) -> Bool { a == b || a == b + "s" || a == b + "es" || a + "s" == b || a + "es" == b }
    private static func tokens(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split { !$0.isLetter && !$0.isNumber && $0 != "&" }.map(String.init)
    }
}

/// Published ranges, shown as information only. The app never fills them in.
public enum TypicalRange {
    /// ISSN position stand on single-stage ultra-marathons, 2019: grams an hour while racing.
    public static let carbsPerHour = 30.0...50.0
    /// The same paper: milliliters an hour, more in heat or humidity.
    public static let fluidsPerHour = 450.0...750.0
    public static let ultraSource = "International Society of Sports Nutrition, 2019"
    /// EFSA, 2015: about 3 mg per kg at once and 400 mg a day raise no safety concerns for healthy adults who aren't pregnant.
    public static let caffeinePerKg = 3.0, caffeinePerDay = 400.0
    public static let caffeineSource = "European Food Safety Authority, 2015"

    /// The most at once for this weight. A heavier athlete isn't shown more than the daily amount.
    public static func caffeineAtOnce(kg: Double) -> Double { min(caffeinePerDay, (caffeinePerKg * kg / 5).rounded() * 5) }
}
