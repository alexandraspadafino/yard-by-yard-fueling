import SwiftUI
import YardCore

@main
struct YardByYardApp: App {
    @State private var model: AppModel
    @State private var isLaunching: Bool
    @State private var skipsIntro = false
    @Environment(\.scenePhase) private var phase

    init() {
        let model = AppModel()
        _model = State(initialValue: model)
        var plays = model.screen == .home
        #if DEBUG
        if CommandLine.arguments.contains("-skipIntro") { plays = false }
        #endif
        // Nobody should wait during a race.
        _isLaunching = State(initialValue: plays)
    }

    var body: some Scene {
        WindowGroup {
            page
                .environment(\.isLaunching, isLaunching)
                .overlayPreferenceValue(BrandKey.self) { brand in
                    if isLaunching {
                        GeometryReader { screen in
                            LaunchAnimation(logo: brand["logo"].map { screen[$0] }, name: brand["name"].map { screen[$0] }, isSkipped: skipsIntro) { isLaunching = false }
                        }
                        .ignoresSafeArea()
                    }
                }
                // Takes the tap that skips the intro. It stays in place afterwards, because removing a view
                // that takes taps makes iOS ignore the next one.
                .overlay { Color.clear.contentShape(.rect).ignoresSafeArea().onTapGesture { skipsIntro = true }.allowsHitTesting(isLaunching).accessibilityHidden(true) }
                .environment(model)
                .onChange(of: phase, initial: true) {
                    guard phase == .active else { return }
                    model.planReminders()
                    Task { await model.reminders.check(); await model.checkAppleAccount() }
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

    @ViewBuilder private var page: some View {
        if model.needsSignIn {
            LaunchColors { SignInPage() }
        } else {
            switch model.screen {
            case .setup where model.draft != nil:
                // No Home button while changing the plan mid-race.
                FollowsSky { SetupView() }.environment(\.goHome, model.isRacing ? nil : { model.goHome() })
            case .race where model.shownBook != nil:
                if let book = model.shownBook { RaceView(book: book).id(book.id) }
            case .profile: FollowsSky { ProfileView() }.environment(\.goHome) { model.goHome() }
            case .account: FollowsSky { AccountPage() }
            case .races: FollowsSky { RacesPage() }.environment(\.goHome) { model.goHome() }
            default: LaunchColors { WelcomeView() }
            }
        }
    }
}

/// The launch animation's purple, for signing in and Home.
struct LaunchColors<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { content.environment(\.theme, .launch).preferredColorScheme(.dark) }
}

/// Colors that change with the time of day, even while the page is open.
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
