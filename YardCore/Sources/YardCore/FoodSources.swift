import CoreGraphics
import Foundation
import ImageIO
import Vision

extension Nutrient {
    /// More than this in one serving is almost certainly a mistake, such as grams entered as milligrams.
    public var mostPerServing: Double {
        switch self {
        case .carbs: 250
        case .sodium, .potassium: 5000
        case .caffeine: 500
        case .calories: 2000
        case .magnesium: 1000
        case .fluids: 3000
        }
    }

    public func isPlausible(_ amount: Double) -> Bool { amount.isFinite && amount >= 0 && amount <= mostPerServing }
}

/// What a barcode or photo gave us, for the athlete to check before saving.
public struct ScannedFood: Equatable, Sendable {
    public var name: String
    public var serving: String
    public var label: NutritionLabel
    /// Every serving size the database knows, with the one the label is for first. Empty when the weight isn't known.
    public var sizes: [ServingSize] = []
    /// Where the numbers come from, when it isn't the database's usual source.
    public var source: String?
    /// Unrounded, for working out other amounts.
    var perGram = NutritionLabel()

    /// What's in an amount by weight, such as 236 g for two bananas.
    public func label(grams: Double) -> NutritionLabel {
        var out = NutritionLabel()
        for n in Nutrient.allCases { if let each = perGram[n] { out[n] = (each * grams * 10).rounded() / 10 } }
        return out
    }
}

/// One way to measure a food, such as "1 medium (118 g)".
public struct ServingSize: Equatable, Hashable, Sendable {
    public let name: String
    /// Milliliters for a drink that's sold by volume.
    public let grams: Double
}

public enum Barcode {
    /// The digits, if they make a real product barcode. The last digit is a check on the others, which catches misreads.
    public static func clean(_ text: String) -> String? {
        let digits = text.filter { !$0.isWhitespace && $0 != "-" }
        guard [8, 12, 13, 14].contains(digits.count), digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let sum = digits.reversed().enumerated().reduce(0) { $0 + $1.element.wholeNumberValue! * ($1.offset % 2 == 0 ? 1 : 3) }
        return sum % 10 == 0 && digits.contains { $0 != "0" } ? digits : nil
    }

    /// What to look up. Small packages use a squeezed 8-digit code, which the database lists in its full 12-digit form.
    public static func candidates(_ text: String) -> [String] {
        [clean(text), expanded(text.filter { !$0.isWhitespace && $0 != "-" }).flatMap(clean)].compactMap { $0 }
    }

    private static func expanded(_ code: String) -> String? {
        let d = code.map(String.init)
        guard d.count == 8, d[0] == "0" || d[0] == "1" else { return nil }
        let middle = switch d[6] {
        case "0", "1", "2": d[1] + d[2] + d[6] + "0000" + d[3] + d[4] + d[5]
        case "3": d[1] + d[2] + d[3] + "00000" + d[4] + d[5]
        case "4": d[1] + d[2] + d[3] + d[4] + "00000" + d[5]
        default: d[1] + d[2] + d[3] + d[4] + d[5] + "0000" + d[6]
        }
        return d[0] + middle + d[7]
    }
}

/// Reads answers from the Open Food Facts database.
public enum OpenFoodFacts {
    /// Only the barcode is sent.
    public static func url(barcode: String) -> URL? {
        URL(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json?fields=product_name,brands,serving_size,serving_quantity,serving_quantity_unit,nutriments")
    }

    /// nil when the product isn't in the database.
    public static func food(from data: Data) -> ScannedFood? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let product = json["product"] as? [String: Any] else { return nil }
        return food(product)
    }

    /// Only the words typed are sent.
    public static func url(search: String) -> URL? {
        var url = URLComponents(string: "https://search.openfoodfacts.org/search")
        url?.queryItems = [URLQueryItem(name: "q", value: search), URLQueryItem(name: "page_size", value: "15"),
                           URLQueryItem(name: "fields", value: "code,product_name,brands,serving_size,serving_quantity,serving_quantity_unit,nutriments")]
        return url?.url
    }

    /// Products with at least their carbs, since the rest would have to be photographed anyway. nil when the answer can't be read.
    public static func foods(fromSearch data: Data, words: String = "") -> [ScannedFood]? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let hits = json["hits"] as? [[String: Any]] else { return nil }
        var seen = Set<String>()
        return hits.compactMap(food).filter { isMatch($0.name, words) }.filter { !$0.name.isEmpty && $0.label[.carbs] != nil && seen.insert("\($0.name.lowercased())|\($0.serving)").inserted }
    }

    /// The database also returns loosely related products, so every word typed has to be in the name.
    private static func isMatch(_ name: String, _ typed: String) -> Bool {
        let parts = PlainFoods.words(name)
        return PlainFoods.words(typed).allSatisfy { w in parts.contains { $0.hasPrefix(PlainFoods.stem(w)) } }
    }

    private static func food(_ product: [String: Any]) -> ScannedFood? {
        func text(_ key: String) -> String { (product[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue ?? (value as? String).flatMap(Double.init) }
        let facts = product["nutriments"] as? [String: Any] ?? [:]
        let size = number(product["serving_quantity"])

        var label = NutritionLabel()
        // The database gives weights in grams. The app uses milligrams for everything but carbs.
        for (nutrient, key, scale) in [(.carbs, "carbohydrates", 1), (.sodium, "sodium", 1000), (.caffeine, "caffeine", 1000), (.calories, "energy-kcal", 1),
                                       (.potassium, "potassium", 1000), (.magnesium, "magnesium", 1000)] as [(Nutrient, String, Double)] {
            let perServing = number(facts[key + "_serving"]) ?? size.flatMap { s in number(facts[key + "_100g"]).map { $0 * s / 100 } }
            guard let amount = perServing.map({ ($0 * scale * 10).rounded() / 10 }), nutrient.isPlausible(amount) else { continue }
            label[nutrient] = amount
        }
        if let size, (product["serving_quantity_unit"] as? String)?.lowercased() == "ml", Nutrient.fluids.isPlausible(size) { label[.fluids] = size }

        var name = text("product_name")
        // Text in one answer, a list like ["xx:Kirkland"] in the other.
        let brands = (product["brands"] as? [String])?.first.map { $0.replacingOccurrences(of: "^[a-z]{2}:", with: "", options: .regularExpression) } ?? text("brands")
        let brand = brands.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        if !brand.isEmpty, name.range(of: brand, options: [.caseInsensitive, .diacriticInsensitive]) == nil { name = "\(brand) \(name)" }
        name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty || label != NutritionLabel() else { return nil }
        var food = ScannedFood(name: name, serving: text("serving_size"), label: label)
        if let size, size > 0, label != NutritionLabel() {
            food.sizes = [ServingSize(name: food.serving.isEmpty ? "1 serving (\(size.formatted()) g)" : food.serving, grams: size)]
            for n in Nutrient.allCases { food.perGram[n] = label[n].map { $0 / size } }
        }
        return food
    }
}

/// Plain foods, such as bananas, from the U.S. Department of Agriculture. The list is part of the app, so it works without signal.
public struct PlainFoods: Sendable {
    private struct Entry: Sendable {
        let food: ScannedFood
        let words: [String]
        /// Stems of the words, without the category some names begin with, such as "Snacks, ".
        let stems: [String]
        /// Other names people type, such as "coke" for cola.
        let others: [String]
        let isEveryday: Bool
        let isRaw: Bool
    }
    private let entries: [Entry]
    private static let categories: Set = ["snacks", "beverages", "soup", "candies", "cookies", "fast foods", "restaurant", "cereals", "cereals ready-to-eat", "nuts"]

    /// Each row is the name, its serving sizes with their grams, then carbs, sodium, caffeine, calories, potassium and magnesium in 100 g.
    /// null is not listed. Everyday foods come with one more item, the other words people type for them, and sometimes a last one, where the numbers are from.
    public init?(_ data: Data) {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else { return nil }
        entries = rows.compactMap { row in
            guard row.count >= 8, let name = row[0] as? String, let listed = row[1] as? [[Any]] else { return nil }
            var sizes = listed.compactMap { s in (s.first as? String).flatMap { text in (s.last as? NSNumber).map { ServingSize(name: text, grams: $0.doubleValue) } } }
            if sizes.isEmpty { sizes = [ServingSize(name: "100 g", grams: 100)] }
            var food = ScannedFood(name: name, serving: sizes[0].name, label: NutritionLabel(), sizes: sizes)
            for (n, value) in zip([Nutrient.carbs, .sodium, .caffeine, .calories, .potassium, .magnesium], row[2..<8]) { food.perGram[n] = (value as? NSNumber).map { $0.doubleValue / 100 } }
            food.label = food.label(grams: sizes[0].grams)
            if row.count > 9 { food.source = row[9] as? String }
            var parts = name.lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let isRaw = parts.dropFirst().first == "raw"
            if parts.count > 1, Self.categories.contains(parts[0]) { parts.removeFirst() }
            let words = Self.words(parts.joined(separator: " "))
            return Entry(food: food, words: Self.words(name), stems: words.map(Self.stem), others: Self.words(row.count > 8 ? row[8] as? String ?? "" : ""), isEveryday: row.count > 8, isRaw: isRaw)
        }
    }

    static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacingOccurrences(of: "&", with: "").replacingOccurrences(of: "'", with: "")
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
    /// "berries" and "berry", "potatoes" and "potato", and "gels" and "gel" are the same word here.
    static func stem(_ w: String) -> String {
        if w.count > 4, w.hasSuffix("ies") { return w.dropLast(3) + "y" }
        if w.count > 4, w.hasSuffix("oes") { return String(w.dropLast(2)) }
        return w.count > 3 && w.hasSuffix("s") && !w.hasSuffix("ss") ? String(w.dropLast()) : w
    }

    /// Foods with a word starting like each one typed, so "ban" finds bananas. Everyday foods come first, then the closest names.
    public func matching(_ typed: String, most: Int = 7) -> [ScannedFood] {
        let wanted = Self.words(typed)
        guard !wanted.isEmpty else { return [] }
        return entries.enumerated().compactMap { index, e -> (Double, ScannedFood)? in
            // Everyday foods are listed with the most used first. Where the word sits in the name matters less for them.
            var score = e.isEveryday ? Double(index) / 5 - 40 : Double(e.food.name.count) / 2 - (e.isRaw ? 10 : 0)
            let late = e.isEveryday ? 2.0 : 12
            for w in wanted {
                let stem = Self.stem(w)
                if let place = e.stems.firstIndex(of: stem) { score += Double(place) * late }
                else if let place = e.stems.firstIndex(where: { $0.hasPrefix(w) || $0.hasPrefix(stem) }) { score += Double(place) * late + 25 }
                else if e.others.contains(where: { $0.hasPrefix(stem) }) { score += 12 }
                // The category still counts, so "snack" and "soup" find something.
                else if e.words.contains(where: { $0.hasPrefix(stem) }) { score += 60 }
                else { return nil }
            }
            return (score, e.food)
        }
        .sorted { $0.0 < $1.0 }.prefix(most).map(\.1)
    }
}

/// Reads a photo of a nutrition label. Everything happens on the phone, and the photo isn't kept.
public enum LabelReader {
    public static func read(_ image: CGImage, orientation: CGImagePropertyOrientation = .up) throws -> ScannedFood {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image, orientation: orientation).perform([request])
        let pieces = (request.results ?? []).compactMap { r in r.topCandidates(1).first.map { (text: $0.string, box: r.boundingBox) } }
        return parse(rows: rows(pieces))
    }

    /// Joins pieces of text that sit on the same line, such as "Sodium" on the left and "110mg" beside it.
    static func rows(_ pieces: [(text: String, box: CGRect)]) -> [String] {
        var rows: [[(text: String, box: CGRect)]] = []
        for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last?.last, abs(last.box.midY - piece.box.midY) < min(last.box.height, piece.box.height) * 0.6 {
                rows[rows.count - 1].append(piece)
            } else { rows.append([piece]) }
        }
        return rows.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ") }
    }

    public static func parse(rows: [String]) -> ScannedFood {
        var label = NutritionLabel(), serving = ""
        let words: [(Nutrient, String)] = [(.carbs, #"(?:total\s+)?carb(?:ohydrate|s|\b)[a-z]*\.?"#), (.sodium, "sodium"), (.caffeine, "caffeine"),
                                           (.potassium, "potassium"), (.magnesium, "magnesium")]
        for (i, row) in rows.enumerated() {
            for (nutrient, word) in words where label[nutrient] == nil {
                // The number must come right after the word. "<1g" is left for the athlete to decide.
                guard let m = match(word + #"\s*[:.]?\s*([0-9oO][0-9oO.,]*)\s*(mg|mcg|g|9)\b"#, row), let n = number(m[1]) else { continue }
                let unit = m[2].lowercased()
                let grams = unit == "g" || unit == "9" // A "g" is often misread as a 9.
                let amount = nutrient == .carbs ? (grams ? n : n / 1000) : unit == "mcg" ? n / 1000 : grams ? n * 1000 : n
                if nutrient.isPlausible(amount) { label[nutrient] = amount }
            }
            if label[.calories] == nil {
                if let n = calories(row), Nutrient.calories.isPlausible(n) {
                    label[.calories] = n
                } else if match(#"\b(calories|calorie|kcal|energy)\s*$"#, row) != nil, i + 1 < rows.count,
                          let m = match(#"^\s*(\#(numeral))\s*$"#, rows[i + 1]), let n = number(m[1]), Nutrient.calories.isPlausible(n) {
                    // The number sits on the line under the word.
                    label[.calories] = n
                }
            }
            if serving.isEmpty, let m = match(#"serving\s+size\s*:?\s*(.+)$"#, row) { serving = m[1].trimmingCharacters(in: .whitespaces) }
        }
        return ScannedFood(name: "", serving: serving, label: label)
    }

    /// A number as OCR might write it: letters that look like digits are read as digits.
    private static let numeral = #"[0-9oOlI][0-9oOlI,.]*"#

    /// Calories in any of the usual forms: "Calories 110", "110 Calories", "Energy 460kJ 110kcal".
    /// A row about calories from fat is skipped, since that's part of the total, not the total.
    static func calories(_ row: String) -> Double? {
        guard match(#"from\s+fat"#, row) == nil else { return nil }
        for pattern in [#"(\#(numeral))\s*kcal"#,
                        #"\b(?:calories|calorie|cal)\b\s*:?\s*(\#(numeral))"#,
                        #"(\#(numeral))\s*(?:calories|calorie|cal)\b"#] {
            if let m = match(pattern, row), let n = number(m[1]) { return n }
        }
        return nil
    }

    private static func match(_ pattern: String, _ text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
    }

    private static func number(_ text: String) -> Double? {
        var t = text.replacingOccurrences(of: "o", with: "0", options: .caseInsensitive)
            .replacingOccurrences(of: "l", with: "1", options: .caseInsensitive).replacingOccurrences(of: "I", with: "1")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
        // 1,200 is a thousand and more. 24,5 is a decimal.
        if t.range(of: #"^\d{1,3}(,\d{3})+$"#, options: .regularExpression) != nil { t = t.replacingOccurrences(of: ",", with: "") }
        return Double(t.replacingOccurrences(of: ",", with: "."))
    }
}
