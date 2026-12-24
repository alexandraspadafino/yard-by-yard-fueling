import Foundation

public struct Nutrients: Codable, Equatable, Sendable {
    public var carbs, sodium, caffeine, calories, potassium, magnesium, fluids: Double

    public init(carbs: Double = 0, sodium: Double = 0, caffeine: Double = 0, calories: Double = 0,
                potassium: Double = 0, magnesium: Double = 0, fluids: Double = 0) {
        self.carbs = carbs; self.sodium = sodium; self.caffeine = caffeine; self.calories = calories
        self.potassium = potassium; self.magnesium = magnesium; self.fluids = fluids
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

public struct Food: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    /// Per serving. nil when the crew typed a name and nutrition still has to be added.
    public var nutrients: Nutrients?
    public var isFavorite: Bool
    /// False for powders, pills and water, which come from the schedule and are never suggested as food.
    public var canSuggest: Bool

    public init(id: UUID = UUID(), name: String, nutrients: Nutrients?, isFavorite: Bool = false, canSuggest: Bool = true) {
        self.id = id; self.name = name; self.nutrients = nutrients
        self.isFavorite = isFavorite; self.canSuggest = canSuggest
    }
}
