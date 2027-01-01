import SwiftUI
import YardCore

/// The Analytics tab. After End race it opens on a connect prompt, then Analyzing.
/// Connecting isn't set up yet, so the sources are shown but can't be tapped, and the analysis itself is a placeholder.
struct AnalyticsTab: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    let book: RaceBook

    var body: some View {
        if !book.hasEnded {
            TabPage(title: "Analytics") {
                Text("When the race ends, its analysis shows here.").font(.yard(16))
            }
        } else if model.analysisStarted.contains(book.id) {
            TabPage(title: "Analyzing") {
                Text("The analysis isn't set up yet. The race records are saved on this phone.").font(.yard(16))
            }
        } else {
            TabPage(title: "Analytics") {
                Text("Bring in heart rate and pace?").font(.yard(20, bold: true))
                Text("Connect the watch or app the athlete used. It's read once, after the race, and the records here don't change.").font(.yard(16))
                // Not connected yet, so these can't be tapped.
                Button("Connect Apple Health") {}.buttonStyle(SecondButton()).disabled(true)
                Button("Connect Strava") {}.buttonStyle(SecondButton()).disabled(true)
                Text("Connecting isn't set up yet.").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                Button("Skip for now") { model.startAnalysis(book) }.buttonStyle(MainButton()).padding(.top, 8)
            }
        }
    }
}
