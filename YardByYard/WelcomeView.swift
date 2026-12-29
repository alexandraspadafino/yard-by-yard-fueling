import AuthenticationServices
import SwiftUI
import YardCore

/// The layout the sign-in and Home screens share: the logo and name on top, a picture, and buttons at the bottom.
private struct BrandPage<Middle: View, Buttons: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder let middle: Middle
    @ViewBuilder let buttons: Buttons

    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 12) {
                    BrandHeader().padding(.top, 12)
                    VStack(spacing: 12) {
                        middle
                        Spacer(minLength: 8)
                        buttons
                    }
                    .appearsAfterLaunch()
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(theme.ink))
                .padding(.horizontal, 16).padding(.bottom, 12)
                .frame(minHeight: screen.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(theme.background).ignoresSafeArea())
    }
}

/// Fades into the purple at the bottom, so it has no hard edge.
private struct Picture: View {
    var body: some View {
        WelcomeScene().padding(.horizontal, -16)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.82), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).padding(.horizontal, -16))
    }
}

struct SignInPage: View {
    @Environment(AppModel.self) private var model
    @State private var problem: String?

    var body: some View {
        BrandPage {
            Picture()
            Text("Plan it before the race. Log it during the race.").font(.yard(16))
        } buttons: {
            if let problem { Text(problem).font(.yard(16, bold: true)) }
            SignInWithAppleButton(.signIn) { $0.requestedScopes = [.fullName] } onCompletion: { result in
                switch result {
                case .success(let answer):
                    guard let person = answer.credential as? ASAuthorizationAppleIDCredential else { return }
                    let name = person.fullName?.givenName.flatMap { $0.isEmpty ? nil : $0 }
                    model.signIn(appleID: person.user, name: name)
                case .failure(let error):
                    // Closing Apple's sheet isn't a problem to report.
                    if (error as? ASAuthorizationError)?.code != .canceled { problem = "Apple sign-in didn't work. Try again, or continue without an account." }
                }
            }
            // Apple allows only black or white.
            .signInWithAppleButtonStyle(.black)
            .frame(height: 58).clipShape(.rect(cornerRadius: 16))
            Button("Continue without an account") { model.continueWithoutAccount() }
                .buttonStyle(SecondButton())
        }
    }
}

/// Home.
struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    private var raceTitle: String {
        if let draft = model.draft {
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? "Continue setting up" : "Continue \(name)"
        }
        return model.goingName.map { "Continue \($0)" } ?? "I'm racing"
    }

    var body: some View {
        BrandPage {
            Picture()
            Text("Plan it before the race. Log it with your crew during the race.").font(.yard(16))
        } buttons: {
            Button(raceTitle) { model.race() }.buttonStyle(MainButton())
            // Until crew sharing is built.
            VStack(spacing: 2) {
                Text("I'm crewing").font(.yard(16, bold: true))
                Text("Coming soon").font(.yard(13, bold: true))
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(theme.ink).opacity(0.6), lineWidth: 2))
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                link("Profile", "person.fill") { model.open(.profile) }
                if !model.finishedBooks.isEmpty { link("My races", "flag.checkered") { model.open(.races) } }
                link("Account", "gearshape.fill") { model.open(.account) }
            }
        }
    }

    private func link(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold)).accessibilityHidden(true)
                Text(title).font(.yard(13, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(SecondButton())
    }
}

struct AccountPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var confirmsDelete = false

    var body: some View {
        let isApple = model.account?.isApple == true
        SetupPage(title: "Account", back: { model.goHome() }) {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(isApple ? "Signed in with Apple" : "No account").font(.yard(16, bold: true))
                    Text(isApple ? "Your races and profile are kept on this phone." : "Everything works without one. Your races and profile are kept on this phone.")
                        .font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
            }
            Button(isApple ? "Sign out" : "Sign in") { model.signOut() }.buttonStyle(MainButton())
            if isApple { Text("Signing out keeps your races on this phone.").font(.yard(13)) }
            Button(isApple ? "Delete account" : "Delete everything on this phone") { confirmsDelete = true }.buttonStyle(SecondButton()).padding(.top, 24)
            Text("This app isn't medical advice.").font(.yard(13)).padding(.top, 12)
        } footer: { EmptyView() }
        .alert(isApple ? "Delete your account?" : "Delete everything?", isPresented: $confirmsDelete) {
            Button("Delete", role: .destructive) { model.deleteAccount() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes your profile and every race on this phone. It can't be undone."
                 + (isApple ? " To also remove the app from your Apple Account, open Settings, tap your name, then Sign in with Apple." : ""))
        }
    }
}
