import Foundation
import Observation
import YardCore

/// Everything the app remembers, kept in one file on the phone.
@Observable
final class AppModel {
    private struct Saved: Codable, Equatable {
        var draft: RaceDraft?
        var books: [RaceBook] = []
    }

    private var saved = Saved() { didSet { if saved != oldValue { save() } } }
    /// Setup reopens by itself when there are unfinished answers.
    private(set) var isInSetup = true
    var saveFailed = false
    var loadFailed = false

    var draft: RaceDraft? {
        get { saved.draft }
        set { saved.draft = newValue }
    }
    var books: [RaceBook] { saved.books }

    private let file: URL

    init() {
        let folder = URL.applicationSupportDirectory
        file = folder.appending(path: "races.json")
        #if DEBUG
        if CommandLine.arguments.contains("-startFresh") { try? FileManager.default.removeItem(at: file) }
        #endif
        #if DEBUG
        // Lets tests begin at the Foods question.
        if CommandLine.arguments.contains("-startAtFoods") {
            startSetup()
            draft?.name = "Pine Hollow Backyard"
            draft?.choose(.backyard)
            draft?.tracking = .loop
            draft?.step = 6
            return
        }
        if CommandLine.arguments.contains("-startAtGoals") {
            startSetup()
            draft?.name = "Pine Hollow Backyard"
            draft?.choose(.backyard)
            draft?.tracking = .loop
            draft?.foods = [("BPN Go Gel", 24, 110, true), ("Rice Krispies Treat", 17, 105, false), ("Fruit snacks", 19, 35, false), ("Pretzel bag", 23, 320, false), ("Banana", 27, 1, false)]
                .map { Food(name: $0.0, label: NutritionLabel([.carbs: $0.1, .sodium: $0.2, .caffeine: 0]), isFavorite: $0.3) }
            draft?.step = 7
            return
        }
        #endif
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            saved = try JSONDecoder().decode(Saved.self, from: Data(contentsOf: file))
        } catch {
            // Never overwrite a race that couldn't be read.
            loadFailed = true
            try? FileManager.default.moveItem(at: file, to: folder.appending(path: "races-unreadable-\(UUID().uuidString).json"))
        }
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
        isInSetup = true
        guard draft == nil else { return }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
        var start = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: tomorrow)
        start.hour = 7
        start.minute = 0
        draft = RaceDraft(start: start)
    }

    /// Back to Welcome. The answers are kept, and "I'm racing" picks them up again.
    func leaveSetup() { isInSetup = false }
}
