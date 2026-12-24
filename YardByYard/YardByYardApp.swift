import SwiftUI
import YardCore

@main
struct YardByYardApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if model.draft != nil, model.isInSetup {
                    SetupView().environment(\.theme, Theme(.midday))
                } else if model.draft == nil, let book = model.shownBook {
                    RaceView(book: book).id(book.id)
                } else if model.draft == nil, !model.books.isEmpty {
                    RacesPage().environment(\.theme, Theme(.midday))
                } else {
                    WelcomeView().environment(\.theme, Theme(.sunrise))
                }
            }
            .environment(model)
            .onChange(of: phase, initial: true) {
                guard phase == .active else { return }
                model.planReminders()
                Task { await model.reminders.check() }
            }
            .alert("Your changes aren't being saved", isPresented: $model.saveFailed) {
                Button("OK") {}
            } message: {
                Text("The phone may be out of storage. Free up some space, then make any change to try again.")
            }
            .alert("Your saved races couldn't be opened", isPresented: $model.loadFailed) {
                Button("OK") {}
            } message: {
                Text("The file was kept on this phone, and the app started a new one.")
            }
        }
    }
}
