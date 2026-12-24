import SwiftUI
import YardCore

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var showsCrewNote = false

    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 12) {
                    Text("Yard by Yard")
                        .font(.yard(38, bold: true, as: .largeTitle)).foregroundStyle(Color(theme.skyInk))
                        .minimumScaleFactor(0.7).lineLimit(1).padding(.top, 32)
                        .accessibilityAddTraits(.isHeader)
                    Text("Your race fueling, loop by loop.").font(.yard(14.5)).foregroundStyle(Color(theme.skyInk))
                    WelcomeScene().padding(.horizontal, -18)
                    Text("Plan it before the race. Log it with your crew during the race.").font(.yard(14.5))
                    Spacer(minLength: 12)
                    Button("I'm racing") { model.startSetup() }.buttonStyle(MainButton())
                    Button("I'm crewing") { showsCrewNote = true }.buttonStyle(OutlineButton())
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(theme.ink))
                .padding(.horizontal, 18).padding(.bottom, 12)
                .frame(minHeight: screen.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            LinearGradient(stops: [.init(color: Color(theme.skyTop), location: 0), .init(color: Color(theme.skyBottom), location: 0.45),
                                   .init(color: Color(theme.background), location: 0.72)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        }
        // Temporary, until crew sharing is built in phase 2.
        .alert("Crew sharing isn't ready yet", isPresented: $showsCrewNote) { Button("OK") {} } message: {
            Text("Soon, you'll join with a link or code from your athlete.")
        }
    }
}
