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

    public init(id: UUID = UUID(), name: String, serving: String? = nil, label: NutritionLabel = NutritionLabel(), isFavorite: Bool = false, canSuggest: Bool = true) {
        self.id = id; self.name = name; self.serving = serving; self.label = label
        self.isFavorite = isFavorite; self.canSuggest = canSuggest
    }

    /// What must be filled in before the app can suggest this food. Empty when it's ready, or when it goes on a schedule.
    public var neededForSuggestions: [Nutrient] {
        canSuggest ? [.carbs, .sodium, .caffeine].filter { label[$0] == nil } : []
    }
}
