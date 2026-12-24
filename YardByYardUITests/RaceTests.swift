import XCTest

final class RaceTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func snap(_ name: String) {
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
}
