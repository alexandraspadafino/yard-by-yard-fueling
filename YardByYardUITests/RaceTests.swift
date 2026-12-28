import XCTest

final class RaceTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func snap(_ name: String) {
        usleep(600_000) // Lets a tapped button finish fading back in.
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func text(_ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func tap(_ button: String) {
        XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 5), button)
        app.buttons[button].tap()
    }

    func testAthleteIsIn() {
        app.launchArguments = ["-startFresh", "-startAtRace"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Loop 1"].waitForExistence(timeout: 10))
        tap("Athlete is in")
        XCTAssertTrue(app.staticTexts["Loop 2"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("Loop 2 starts in").exists)
        snap("30 Athlete is in")
        sleep(1) // The page ignores taps for its first half second.

        // A mistaken tap can be taken back.
        tap("Athlete isn't in yet")
        XCTAssertTrue(app.staticTexts["Loop 1"].waitForExistence(timeout: 5))
        tap("Athlete is in")
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
        sleep(1)

        let first = text("To reach the goals").label
        tap("Show another")
        XCTAssertNotEqual(text("Loop total:").label, first)
        tap("Log scheduled items")
        XCTAssertTrue(text("25 g logged").waitForExistence(timeout: 5))
        XCTAssertFalse(text("nutrition is missing").exists)
        XCTAssertTrue(app.buttons["Let me pick"].isHittable)
        tap("Log this")
        XCTAssertTrue(text("Logged for loop 2").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Log this"].exists)
        snap("31 Logged")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Undo '")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5), "Undo brings the suggestion back")
        XCTAssertTrue(text("25 g logged").exists, "Undo leaves the scheduled items alone")

        // Closing the app here comes back to this page.
        app.terminate()
        app.launchArguments = ["-atNight"]
        app.launch()
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 10))
        snap("32 Night")
        sleep(1)
        tap("Log this")
        tap("Done")
        XCTAssertTrue(app.buttons["Athlete is in"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("Next caffeine").exists)
        snap("33 Race screen")
        tap("Athlete is in")
        XCTAssertTrue(app.staticTexts["Loop 3"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("Nothing logged yet").exists)
        XCTAssertFalse(app.buttons["Log scheduled items"].exists, "Nothing is scheduled on loop 3")
    }

    func testLetMePickAndNotes() {
        app.launchArguments = ["-startFresh", "-startAtRace"]
        app.launch()
        tap("Athlete is in")
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
        sleep(1)
        tap("Let me pick")
        tap("More: Banana")
        tap("More: Banana")
        // 54 g of banana, plus 25 g of carb powder still to come.
        XCTAssertTrue(text("Loop total: 79 g carbs").waitForExistence(timeout: 3))
        snap("34 Let me pick")
        app.swipeUp()
        app.textFields["Not on the list? Type it"].tap()
        app.typeText("Quesadilla\n")
        app.swipeUp()
        tap("Add a note")
        XCTAssertTrue(app.buttons["Nausea"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save note"].isEnabled)
        app.buttons["Nausea"].tap()
        snap("35 Note")
        tap("Save note")
        XCTAssertTrue(app.buttons["Remove note"].waitForExistence(timeout: 5))
        tap("Log these")
        XCTAssertTrue(text("2\u{a0}×\u{a0}Banana + Quesadilla").waitForExistence(timeout: 5))
        XCTAssertTrue(text("Some nutrition is missing").exists, "A food with no nutrition is never counted as 0")
        tap("Undo")
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
    }

    func testLogFoodWhenTrackingByTime() {
        app.launchArguments = ["-startFresh", "-startAtRace", "-byTime"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Hour 2"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Athlete is in"].exists)
        tap("Log food")
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Athlete isn't in yet"].exists)
        sleep(1)
        tap("Log this")
        tap("Done")
        XCTAssertTrue(app.buttons["Log food"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("Not logged yet: ").exists)
    }

    func testFixingTheLogAndFinishing() {
        app.launchArguments = ["-startFresh", "-startAtRace"]
        app.launch()
        tap("Athlete is in")
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
        sleep(1)
        tap("Log this")
        tap("Done")

        tap("Log tab")
        XCTAssertTrue(text("Loop 2: ").waitForExistence(timeout: 5))
        XCTAssertTrue(text("goal 75").exists)
        snap("40 Chart")
        app.buttons["Entries"].tap()
        XCTAssertTrue(text("logged by Athlete").waitForExistence(timeout: 5))
        tap("Add to loop 1")
        tap("More: Banana")
        XCTAssertTrue(text("Loop total: 27 g carbs").exists)
        tap("More: Banana")
        tap("Log these")
        let bananas = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "2\u{a0}×\u{a0}Banana")).firstMatch
        XCTAssertTrue(bananas.waitForExistence(timeout: 5), "Loop 1 can be logged too")
        snap("41 Entries")
        bananas.tap()
        tap("Half")
        snap("42 Fix entry")
        tap("Save")
        XCTAssertTrue(bananas.waitForNonExistence(timeout: 5))

        // Foods can be filled in during the race.
        tap("Foods tab")
        XCTAssertTrue(app.buttons["Favorite: Banana"].waitForExistence(timeout: 5))
        snap("43 Foods")
        app.buttons["Favorite: Banana"].tap()
        XCTAssertTrue(app.buttons["Favorite: Banana"].isSelected)

        tap("Crew tab")
        app.buttons["Always night"].tap()
        snap("44 Crew")
        tap("Log tab")
        snap("45 Chart at night")
        tap("Crew tab")
        app.buttons["Always day"].tap()
        tap("End race")
        XCTAssertTrue(text("come in from 1 loop").waitForExistence(timeout: 5))
        tap("Keep going")
        tap("End race")
        XCTAssertEqual(app.textFields["Distance covered, miles"].value as? String, "4.17")
        snap("46 End race")
        app.buttons.matching(identifier: "End race").allElementsBoundByIndex.last { $0.isHittable }!.tap()
        XCTAssertTrue(app.staticTexts["1 loop"].waitForExistence(timeout: 5))
        snap("47 Summary")

        for _ in 0..<4 { app.swipeUp() }
        tap("The race isn't over")
        tap("Crew tab")
        tap("End race")
        XCTAssertTrue(app.textFields["Distance covered, miles"].waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "End race").allElementsBoundByIndex.last { $0.isHittable }!.tap()
        XCTAssertTrue(app.staticTexts["1 loop"].waitForExistence(timeout: 5))
        tap("Done")
        XCTAssertTrue(app.staticTexts["My races"].waitForExistence(timeout: 5))
        snap("48 My races")
        XCTAssertTrue(text("4.2 miles").exists)

        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.staticTexts["My races"].waitForExistence(timeout: 10))
        text("Pine Hollow Backyard").tap()
        XCTAssertTrue(app.staticTexts["1 loop"].waitForExistence(timeout: 5))
    }

    func testLongRace() {
        app.launchArguments = ["-startFresh", "-startAtRace", "-longRace"]
        app.launch()
        tap("Log tab")
        XCTAssertTrue(text("Loop 27: ").waitForExistence(timeout: 5))
        snap("50 Long chart")
        app.buttons["Sodium"].tap()
        snap("51 Long sodium chart")
        app.buttons["Calories"].tap()
        XCTAssertTrue(text("Loop 27: Not listed").waitForExistence(timeout: 5))
        snap("52 Not listed")
        app.buttons["Entries"].tap()
        snap("53 Long entries")
        app.buttons["Times"].tap()
        XCTAssertTrue(text("Loop 26: ").waitForExistence(timeout: 5))
        snap("55 Long times")
        tap("Crew tab")
        tap("End race")
        XCTAssertTrue(text("come in from 26 loops").waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "End race").allElementsBoundByIndex.last { $0.isHittable }!.tap()
        XCTAssertTrue(app.staticTexts["26 loops"].waitForExistence(timeout: 5))
        snap("54 Long summary")
    }

    /// Waits for real alerts from iOS, with the app open and then closed.
    func testReminder() {
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launchArguments = ["-startFresh", "-startAtRace", "-quickReminder"]
        app.launch()
        tap("Athlete is in")
        XCTAssertTrue(app.buttons["Log this"].waitForExistence(timeout: 5))
        sleep(1)
        tap("Done")
        tap("Crew tab")
        app.buttons["1 hour"].tap()
        if phone.buttons["Allow"].waitForExistence(timeout: 3) { phone.buttons["Allow"].tap() }
        snap("60 Reminder choice")
        let alert = phone.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Nothing logged for'")).firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 25), "Alerts while the app is open")
        XCUIDevice.shared.press(.home)
        app.terminate()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 15))
        XCTAssertTrue(alert.waitForExistence(timeout: 25), "Alerts while the app is closed")
        snapPhone("61 Reminder")
        // Off means off.
        app.launchArguments = ["-quickReminder"]
        app.launch()
        tap("Crew tab")
        app.buttons["Off"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 15))
        XCTAssertFalse(alert.waitForExistence(timeout: 14))
    }

    func testLoopAndBreakTimes() {
        app.launchArguments = ["-startFresh", "-startAtRace", "-trail"]
        app.launch()
        XCTAssertTrue(text("Race time").waitForExistence(timeout: 10))
        tap("Athlete is in")
        XCTAssertTrue(text("Break ").waitForExistence(timeout: 5))
        sleep(1)
        snap("70 Break")
        tap("Done")
        XCTAssertFalse(app.buttons["Athlete is in"].exists)
        XCTAssertTrue(app.buttons["Already back from loop 2"].exists)
        snap("71 On break")
        tap("Athlete is out")
        XCTAssertTrue(text("Loop 2 time").waitForExistence(timeout: 5))
        snap("72 Out")
        tap("Athlete isn't out yet")
        tap("Athlete is out")
        tap("Athlete is in")
        XCTAssertTrue(app.staticTexts["Loop 3"].waitForExistence(timeout: 5))
        sleep(1)
        tap("Done")
        // Nobody tapped Athlete is out this time.
        tap("Already back from loop 3")
        XCTAssertTrue(app.staticTexts["Loop 4"].waitForExistence(timeout: 5))
        sleep(1)
        tap("Done")
        tap("Log tab")
        app.buttons["Times"].tap()
        XCTAssertTrue(text("Loop 3: not recorded").waitForExistence(timeout: 5))
        XCTAssertTrue(text("break not recorded").exists)
        snap("73 Times")
        text("break not recorded").tap()
        tap("Add when they went out")
        snap("74 Fix times")
        tap("Save")
        XCTAssertTrue(text("Loop 3: not recorded").waitForNonExistence(timeout: 5))
    }

    private func snapPhone(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
