import XCTest

final class SetupTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func type(_ text: String, into field: String) {
        app.textFields[field].tap()
        app.textFields[field].typeText(text)
        app.buttons["Done"].firstMatch.tap()
    }

    func testBackyardSetupAndReopening() {
        app.launchArguments = ["-startFresh"]
        app.launch()
        XCTAssertTrue(app.buttons["I'm crewing"].waitForExistence(timeout: 10))
        snap("1 Welcome")
        app.buttons["I'm racing"].tap()

        XCTAssertTrue(app.staticTexts["What's the race?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Next"].isEnabled, "The race needs a name")
        type("Pine Hollow Backyard", into: "Race name")
        snap("2 Name")
        app.buttons["Next"].tap()

        XCTAssertTrue(app.staticTexts["When and where?"].waitForExistence(timeout: 5))
        snap("3 When and where")
        app.buttons["Next"].tap()

        XCTAssertTrue(app.staticTexts["What kind of race?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        app.buttons["Backyard"].tap()
        XCTAssertEqual(app.textFields.firstMatch.value as? String, "4.17")
        snap("4 Kind")

        // Closing the app halfway keeps every answer.
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.staticTexts["What kind of race?"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Backyard"].isSelected)
        app.buttons["Next"].tap()

        XCTAssertTrue(app.staticTexts["How do you want to track?"].waitForExistence(timeout: 5))
        app.buttons["By loop"].tap()
        snap("5 Track")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Want a reminder?"].waitForExistence(timeout: 5))
        app.buttons["1 hour"].tap()
        snap("6 Reminder")
        app.buttons["Next"].tap()

        XCTAssertTrue(app.staticTexts["Pine Hollow Backyard"].waitForExistence(timeout: 5))
        snap("7 Saved")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Pine Hollow Backyard"].waitForExistence(timeout: 10), "The race is still there after reopening")
    }

    func testDistanceRaceInKilometers() {
        app.launchArguments = ["-startFresh"]
        app.launch()
        app.buttons["I'm racing"].tap()
        type("River 50", into: "Race name")
        app.buttons["Next"].tap()
        app.buttons["Next"].tap()
        XCTAssertTrue(app.buttons["Distance"].waitForExistence(timeout: 5))
        app.buttons["Distance"].tap()
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        type("50", into: "Race, miles")
        XCTAssertTrue(app.buttons["Next"].isEnabled)
        app.buttons["Kilometers"].tap()
        XCTAssertEqual(app.textFields["Race, km"].value as? String, "80.47")
        snap("8 Distance")
        app.buttons["Back"].tap()
        XCTAssertTrue(app.staticTexts["When and where?"].waitForExistence(timeout: 5))
    }

    /// Needs internet: the town is looked up with Apple Maps.
    func testTownSetsTheTimeZone() {
        app.launchArguments = ["-startFresh"]
        app.launch()
        app.buttons["I'm racing"].tap()
        type("Desert Loop", into: "Race name")
        app.buttons["Next"].tap()
        type("Phoenix, Arizona", into: "Town")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.buttons["Backyard"].waitForExistence(timeout: 12))
        app.buttons["Backyard"].tap()
        app.buttons["Next"].tap()
        app.buttons["By loop"].tap()
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Want a reminder?"].waitForExistence(timeout: 5))
        app.buttons["Next"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Phoenix'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '7:00'")).firstMatch.exists, "Shown in the race's own time")
        snap("9 Town saved")
    }
}
