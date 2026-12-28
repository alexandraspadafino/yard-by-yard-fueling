import SwiftUI
import YardCore

@main
struct YardByYardApp: App {
    @State private var model: AppModel
    @State private var isLaunching: Bool
    @Environment(\.scenePhase) private var phase

    init() {
        let model = AppModel()
        _model = State(initialValue: model)
        // Nobody should wait during a race.
        _isLaunching = State(initialValue: !model.isRacing)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Group {
                    if model.draft != nil, model.isInSetup {
                        FollowsSky { SetupView() }
                    } else if model.draft == nil, let book = model.shownBook {
                        RaceView(book: book).id(book.id)
                    } else if model.draft == nil, !model.books.isEmpty {
                        FollowsSky { RacesPage() }
                    } else {
                        FollowsSky { WelcomeView() }
                    }
                }
                .accessibilityHidden(isLaunching)
                if isLaunching {
                    LaunchAnimation { withAnimation(.easeOut(duration: 0.25)) { isLaunching = false } }
                        .transition(.opacity)
                        .zIndex(1)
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

/// Colors for the screens outside a race, changing with the time of day even while they're open.
private struct FollowsSky<Content: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let content: Content

    var body: some View {
        TimelineView(.everyMinute) { time in
            let theme = Theme(model.sky(at: time.date))
            content.environment(\.theme, theme).preferredColorScheme(theme.isDark ? .dark : .light)
        }
    }
}
