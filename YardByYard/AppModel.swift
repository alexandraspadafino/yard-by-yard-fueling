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
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
        var start = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: tomorrow)
        start.hour = 7
        start.minute = 0
        draft = RaceDraft(start: start)
    }

    func finishQuestions() {
        guard let race = draft?.race() else { return }
        saved = Saved(draft: nil, books: saved.books + [RaceBook(race: race)])
    }
}
