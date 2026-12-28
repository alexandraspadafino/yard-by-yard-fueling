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
