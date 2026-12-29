import Foundation

public enum Nutrient: String, Codable, CaseIterable, CodingKeyRepresentable, Sendable {
    case carbs, sodium, caffeine, calories, potassium, magnesium, fluids
}

/// An amount of every nutrient, used for totals. Grams for carbs, milliliters for fluids, kcal for calories, milligrams for the rest.
public struct Nutrients: Codable, Equatable, Sendable {
    public var carbs, sodium, caffeine, calories, potassium, magnesium, fluids: Double

    public init(carbs: Double = 0, sodium: Double = 0, caffeine: Double = 0, calories: Double = 0,
                potassium: Double = 0, magnesium: Double = 0, fluids: Double = 0) {
        self.carbs = carbs; self.sodium = sodium; self.caffeine = caffeine; self.calories = calories
        self.potassium = potassium; self.magnesium = magnesium; self.fluids = fluids
    }

    public subscript(_ nutrient: Nutrient) -> Double {
        switch nutrient {
        case .carbs: carbs
        case .sodium: sodium
        case .caffeine: caffeine
        case .calories: calories
        case .potassium: potassium
        case .magnesium: magnesium
        case .fluids: fluids
        }
    }

    public static func + (a: Nutrients, b: Nutrients) -> Nutrients {
        Nutrients(carbs: a.carbs + b.carbs, sodium: a.sodium + b.sodium, caffeine: a.caffeine + b.caffeine,
                  calories: a.calories + b.calories, potassium: a.potassium + b.potassium,
                  magnesium: a.magnesium + b.magnesium, fluids: a.fluids + b.fluids)
    }

    public static func * (a: Nutrients, n: Double) -> Nutrients {
        Nutrients(carbs: a.carbs * n, sodium: a.sodium * n, caffeine: a.caffeine * n, calories: a.calories * n,
                  potassium: a.potassium * n, magnesium: a.magnesium * n, fluids: a.fluids * n)
    }
}

/// How fluids are shown and typed. They're always stored in milliliters.
public enum FluidUnit: String, Codable, CaseIterable, Sendable {
    case ounces, milliliters
    public static let millilitersPerOunce = 29.5735295625
    /// The athlete's choice. Set once when the app opens and when the choice changes.
    nonisolated(unsafe) public static var current = FluidUnit.ounces

    public var title: String { self == .ounces ? "oz" : "mL" }
    public func shown(_ milliliters: Double) -> Double { self == .ounces ? milliliters / Self.millilitersPerOunce : milliliters }
    public func milliliters(_ shown: Double) -> Double { self == .ounces ? shown * Self.millilitersPerOunce : shown }
    /// Taps for a quick water entry, in this unit.
    public var quickAmounts: [Double] { self == .ounces ? [4, 8, 16] : [100, 250, 500] }
}

/// What one serving contains. nil means "not listed", which is never the same as 0.
public struct NutritionLabel: Codable, Equatable, Sendable {
    private var values: [Nutrient: Double]

    public init(_ values: [Nutrient: Double] = [:]) { self.values = values }

    public subscript(_ nutrient: Nutrient) -> Double? {
        get { values[nutrient] }
        set { values[nutrient] = newValue }
    }

    public var notListed: Set<Nutrient> { Set(Nutrient.allCases).subtracting(values.keys) }

    /// For adding up. Anything not listed counts as 0 here, so show `notListed` beside any total made from it.
    public var known: Nutrients {
        Nutrients(carbs: self[.carbs] ?? 0, sodium: self[.sodium] ?? 0, caffeine: self[.caffeine] ?? 0,
                  calories: self[.calories] ?? 0, potassium: self[.potassium] ?? 0,
                  magnesium: self[.magnesium] ?? 0, fluids: self[.fluids] ?? 0)
    }
}

public enum SupplementKind: String, Codable, CaseIterable, Sendable {
    case caffeine, carbPowder, electrolytes, gel, other

    public var title: String {
        switch self {
        case .caffeine: "Caffeine"
        case .carbPowder: "Carb powder"
        case .electrolytes: "Electrolytes"
        case .gel: "Gels"
        case .other: "Other"
        }
    }
}

/// Names of things that usually have caffeine.
public enum CaffeineCheck {
    private static let names = ["red bull", "monster", "rockstar", "celsius", "energy drink", "energy shot", "5 hour", "alani nu", "bang energy", "c4 energy", "ghost energy",
                                "coffee", "espresso", "latte", "cappuccino", "cold brew", "caffeine", "caffeinated", "guarana", "yerba mate", "matcha",
                                "black tea", "green tea", "iced tea", "cola", "coke", "pepsi", "dr pepper", "mountain dew", "mtn dew"]
    public static func isLikely(_ name: String) -> Bool {
        let all = " " + PlainFoods.words(name).joined(separator: " ") + " "
        return names.contains { all.contains(" \($0) ") }
    }
}

/// Names of things that are clearly a supplement, for when they're added as food.
public enum SupplementCheck {
    private static let electrolytes = ["electrolyte", "electrolytes", "salt tab", "salt tabs", "salt tablet", "salt tablets", "salt pill", "salt pills", "salt cap", "salt caps", "salt capsule", "salt capsules",
                                       "salt stick", "saltstick", "sodium tab", "sodium tabs", "sodium tablet", "sodium tablets", "sodium pill", "sodium pills", "sodium capsule", "sodium capsules", "s caps", "scaps",
                                       "endurolytes", "lmnt", "nuun", "liquid iv", "liquid i v", "drip drop", "dripdrop", "pedialyte", "hydralyte", "hydration mix", "hydration powder", "hydration multiplier"]
    private static let powders = ["carb powder", "carbohydrate powder", "carb mix", "carb drink mix", "maltodextrin", "tailwind endurance", "tailwind nutrition"]
    private static let eaten: Set = ["gel", "gels", "chew", "chews", "gummy", "gummies", "bar", "bars", "waffle", "waffles"]

    /// nil for anything that could be a regular food.
    public static func kind(_ name: String) -> SupplementKind? {
        let words = PlainFoods.words(name), all = " " + words.joined(separator: " ") + " "
        guard eaten.isDisjoint(with: words) else { return nil }
        if powders.contains(where: { all.contains(" \($0) ") }) { return .carbPowder }
        return electrolytes.contains { all.contains(" \($0) ") } ? .electrolytes : nil
    }
}

public struct Food: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    /// What one serving is, such as "1 gel".
    public var serving: String?
    /// Per serving. Empty when the crew typed a name and nutrition still has to be added.
    public var label: NutritionLabel
    public var isFavorite: Bool
    /// False for powders, pills and water, which come from the schedule and are never suggested as food.
    public var canSuggest: Bool
    /// True for drinks, which also have fluids and caffeine. Optional so foods saved before this existed still load.
    public var isDrink: Bool?
    /// True for a food deleted mid-race after it was eaten. It isn't suggested any more, but it's still food, not a supplement.
    public var wasFood: Bool?
    /// What kind of supplement this is, chosen by the athlete. nil for foods, and for supplements saved before this existed.
    public var supplementKind: SupplementKind?

    /// True once the athlete picked the category, so the app never moves it again.
    public var choseKind: Bool?

    /// Moves something added as food to electrolytes or carb powder when its name says so.
    public mutating func sortByName() {
        guard choseKind != true, canSuggest, supplementKind == nil, let kind = SupplementCheck.kind(name) else { return }
        canSuggest = false; supplementKind = kind; isFavorite = false
    }

    /// The group a supplement is shown under. It's decided by the label, so something scanned into the wrong
    /// category moves to the right one. A gel stays a gel, because its label looks like a carb powder's,
    /// and electrolytes stay electrolytes, because many mixes have some carbs too.
    /// With no clue on the label, the category it was added in is kept.
    public var kind: SupplementKind {
        if (label[.caffeine] ?? 0) > 0 || (supplementKind == .caffeine && label[.caffeine] == nil) { return .caffeine }
        if supplementKind == .gel { return .gel }
        if supplementKind == .electrolytes { return .electrolytes }
        if (label[.carbs] ?? 0) >= 5 { return .carbPowder }
        if (label[.sodium] ?? 0) > 0 { return .electrolytes }
        return supplementKind ?? .other
    }

    /// Goes with the water, not with the food or the other things to carry. Something with caffeine isn't, because that has its own times.
    public var isElectrolyte: Bool { !canSuggest && wasFood != true && (label[.caffeine] ?? 0) == 0 && (kind == .electrolytes || supplementKind == .electrolytes) }

    /// Mixed into the loop's water: carb powder and electrolytes, but nothing that's swallowed whole.
    public var goesInBottle: Bool {
        guard !canSuggest, wasFood != true, kind == .carbPowder || isElectrolyte else { return false }
        // Salt tabs are swallowed. Other tablets, such as Nuun, dissolve in the bottle.
        let words = Set(PlainFoods.words("\(name) \(serving ?? "")"))
        if !words.isDisjoint(with: ["salt", "sodium"]), !words.isDisjoint(with: ["tab", "tabs", "tablet", "tablets"]) { return false }
        return words.isDisjoint(with: ["pill", "pills", "capsule", "capsules", "cap", "caps", "saltstick", "softgel", "softgels", "chew", "chews"])
    }

    /// Carb powder, or an electrolyte mix with carbs. Its carbs are extra and never count toward the carb goal, which is for food.
    public var isBottleCarbs: Bool { goesInBottle && (label[.carbs] ?? 0) > 0 }
    /// What one serving adds toward the goals: everything on the label, except carbs in the bottle.
    public var towardGoals: Nutrients {
        var sum = label.known
        if isBottleCarbs { sum.carbs = 0 }
        return sum
    }

    public init(id: UUID = UUID(), name: String, serving: String? = nil, label: NutritionLabel = NutritionLabel(), isFavorite: Bool = false, canSuggest: Bool = true, isDrink: Bool? = nil) {
        self.id = id; self.name = name; self.serving = serving; self.label = label
        self.isFavorite = isFavorite; self.canSuggest = canSuggest; self.isDrink = isDrink
    }

    /// What must be filled in before the app can suggest this food. Empty when it's ready, or when it goes on a schedule.
    public var neededForSuggestions: [Nutrient] {
        canSuggest ? [.carbs].filter { label[$0] == nil } : []
    }

    /// True when the totals would be short because of this food. Pills and powders often list only what they're for,
    /// so they count only when nothing is filled in, or when it's the caffeine that's missing.
    public var needsNutrition: Bool { needsCaffeine || (canSuggest ? label[.carbs] == nil || label[.sodium] == nil : label == NutritionLabel()) }

    /// Added as caffeine, or named like something that has it. The brand database often leaves caffeine out, and then
    /// the caffeine totals would be too low without anyone noticing.
    public var mayHaveCaffeine: Bool { supplementKind == .caffeine || CaffeineCheck.isLikely(name) }
    /// 0 counts as an answer.
    public var needsCaffeine: Bool { mayHaveCaffeine && label[.caffeine] == nil }

    /// Milligrams in one serving. Less than this is a trace, such as in chocolate. A cola has about 34.
    public static let caffeineDose = 10.0
    /// Enough caffeine that the athlete should choose when to have it.
    public var hasCaffeineDose: Bool { (label[.caffeine] ?? 0) >= Self.caffeineDose }
    /// A regular food with no more than a trace of caffeine. One that probably has caffeine but doesn't list it is held back until it's filled in.
    public var isSuggested: Bool { canSuggest && !hasCaffeineDose && !needsCaffeine }

    /// Plain water, logged by the ounce. It's never in the athlete's list, the suggestions or the schedule.
    public static let water: Food = {
        var label = NutritionLabel()
        for nutrient in Nutrient.allCases { label[nutrient] = 0 }
        label[.fluids] = FluidUnit.millilitersPerOunce
        return Food(id: UUID(uuidString: "00000000-0000-4000-8000-00000000AA7E")!, name: "Water", serving: "1 oz", label: label, canSuggest: false, isDrink: true)
    }()
}
