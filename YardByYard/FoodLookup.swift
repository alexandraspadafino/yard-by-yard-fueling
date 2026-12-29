import Foundation
import YardCore

enum FoodLookup {
    enum Result { case found(ScannedFood), notFound, noAnswer }

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 10
        c.timeoutIntervalForResource = 15
        c.httpAdditionalHeaders = ["User-Agent": "YardByYard/0.1"]
        return URLSession(configuration: c)
    }()

    struct Hit: Identifiable {
        let id: Int
        let food: ScannedFood
        /// The kind being added, so a missing caffeine amount shows before it's picked.
        func detail(_ kind: SupplementKind?) -> String {
            func short(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0...1))) }
            let caffeine = food.label[.caffeine].map { $0 > 0 ? ", \(short($0)) mg caffeine" : "" } ?? (kind == .caffeine || CaffeineCheck.isLikely(food.name) ? ", caffeine not listed" : "")
            return "\(food.serving.isEmpty ? "" : food.serving + ", ")\(short(food.label[.carbs] ?? 0)) g carbs\(caffeine)"
        }
    }

    /// Read once, the first time it's needed.
    private static let plain = Bundle.main.url(forResource: "PlainFoods", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap(PlainFoods.init)

    /// From the list in the app, so it's quick enough to run with every letter.
    static func suggestions(_ words: String) async -> [Hit] {
        await Task.detached { hits(plain?.matching(words) ?? []) }.value
    }

    /// Branded products. Only the words typed are sent. The database doesn't allow a search with every letter, so this waits for a tap.
    static func brands(_ words: String) async -> [Hit]? {
        await answer(OpenFoodFacts.url(search: words)).flatMap { OpenFoodFacts.foods(fromSearch: $0, words: words) }.map(hits)
    }

    private static func hits(_ foods: [ScannedFood]) -> [Hit] { foods.enumerated().map { Hit(id: $0, food: $1) } }

    private static func answer(_ url: URL?) async -> Data? {
        guard let url, let (data, response) = try? await session.data(from: url), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    /// Looks up a barcode in Open Food Facts. Only the barcode is sent.
    static func find(_ barcodes: [String]) async -> Result {
        for code in barcodes {
            guard let url = OpenFoodFacts.url(barcode: code) else { continue }
            guard let (data, response) = try? await session.data(from: url), let status = (response as? HTTPURLResponse)?.statusCode,
                  status == 200 || status == 404 else { return .noAnswer }
            if let food = OpenFoodFacts.food(from: data) { return .found(food) }
        }
        return .notFound
    }
}
