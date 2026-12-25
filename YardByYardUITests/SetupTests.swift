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
        // At the right edge, so the cursor goes after anything already there.
        app.textFields[field].coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        app.textFields[field].typeText(text)
        // The app's Done button, not the keyboard's own "done" key.
        app.buttons.matching(NSPredicate(format: "label == 'Done'")).firstMatch.tap()
    }

    private func addBanana() {
        app.buttons["Add a food"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Type it in'")).firstMatch.tap()
        XCTAssertFalse(app.buttons["Save food"].isEnabled, "A food needs a name")
        type("Banana", into: "Name")
        type("27", into: "Carbs, g")
        type("1", into: "Sodium, mg")
        app.buttons["Save food"].tap()
    }

    func testGoals() {
        app.launchArguments = ["-startFresh", "-startAtGoals"]
        app.launch()
        XCTAssertTrue(app.staticTexts["How much per loop?"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Next"].isEnabled, "The athlete has to set the goals")
        snap("14 Goals empty")
        type("70", into: "Carbs, g")
        app.buttons["More: Carbs, g"].tap()
        XCTAssertEqual(app.textFields["Carbs, g"].value as? String, "75")
        type("500", into: "Sodium, mg")
        let idea = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS ' g carbs, ' AND label CONTAINS ' mg sodium'")).firstMatch
        XCTAssertTrue(idea.waitForExistence(timeout: 5), "Ideas from the athlete's own foods")
        snap("15 Goals")

        app.buttons["Change it from a later loop"].tap()
        XCTAssertFalse(app.buttons["Save"].isEnabled, "A starting loop is needed")
        type("12", into: "Starting with loop")
        app.buttons["Less: Carbs, g"].tap()
        snap("16 Later goals")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["From loop 12: 70 g carbs, 500 mg sodium"].waitForExistence(timeout: 5))

        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["From loop 12: 70 g carbs, 500 mg sodium"].waitForExistence(timeout: 10), "Goals are kept after closing the app")
    }

    private func text(_ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func tile(_ name: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch }

    func testCaffeineAndSchedule() {
        app.launchArguments = ["-startFresh", "-startAtCaffeine"]
        app.launch()
        XCTAssertTrue(app.staticTexts["When do you want caffeine?"].waitForExistence(timeout: 10))
        app.buttons["Add a time"].tap()
        XCTAssertTrue(tile("Caffeine gel").isSelected, "The only food with caffeine is already picked")
        snap("17 Add caffeine")
        app.buttons["Save"].tap()
        XCTAssertTrue(text("Caffeine gel, 1 serving, 35 mg caffeine").waitForExistence(timeout: 5))
        snap("18 Caffeine")
        app.buttons["Next"].tap()

        XCTAssertTrue(app.staticTexts["Anything on a schedule?"].waitForExistence(timeout: 5))
        app.buttons["Add an item"].tap()
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        tile("Sodium pill").tap()
        app.swipeUp()
        app.buttons["By amount"].tap()
        type("400", into: "Sodium, mg")
        XCTAssertTrue(app.staticTexts["That's 2 servings."].waitForExistence(timeout: 3))
        app.swipeUp()
        type("2", into: "Every how many loops")
        app.swipeUp()
        app.buttons["Carried"].tap()
        snap("19 Set a schedule")
        app.buttons["Save"].tap()
        XCTAssertTrue(text("400 mg sodium (2 servings) every 2 loops, from loop 2. Carried.").waitForExistence(timeout: 5))

        app.buttons["Add an item"].tap()
        tile("Carb powder").tap()
        app.swipeUp()
        type("1", into: "Servings")
        app.buttons["Certain loops"].tap()
        type("1", into: "Which loops")
        XCTAssertFalse(app.buttons["Save"].isEnabled, "Nothing is planned for loop 1")
        type("0-12", into: "Which loops")
        app.buttons["Save"].tap()
        XCTAssertTrue(text("1 serving only on loops 10-12. At the stop.").waitForExistence(timeout: 5))
        snap("20 Schedule")

        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(text("only on loops 10-12").waitForExistence(timeout: 10), "The schedule is kept after closing the app")
        tile("Carb powder").tap()
        for _ in 0..<3 { app.swipeUp() }
        app.buttons["Delete from schedule"].tap()
        XCTAssertTrue(app.buttons["See my plan"].waitForExistence(timeout: 5))
        XCTAssertFalse(text("only on loops 10-12").exists)
        app.buttons["See my plan"].tap()
        XCTAssertTrue(app.buttons["Looks right"].waitForExistence(timeout: 5))
    }

    func testReviewStartAndChangeThePlan() {
        app.launchArguments = ["-startFresh", "-startAtCaffeine"]
        app.launch()
        app.buttons["Add a time"].tap()
        app.buttons["Save"].tap()
        app.buttons["Next"].tap()
        app.buttons["See my plan"].tap()
        XCTAssertTrue(app.buttons["Looks right"].waitForExistence(timeout: 5))
        snap("21 Plan")

        // Edit right on the page.
        app.buttons["Edit Goals per loop"].tap()
        app.buttons["More: Carbs, g"].tap()
        app.buttons["Done editing Goals per loop"].tap()
        XCTAssertTrue(text("80 g carbs, 500 mg sodium").waitForExistence(timeout: 3))
        app.buttons["Edit Caffeine"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'More: '")).firstMatch.tap()
        XCTAssertTrue(text("2 servings, 70 mg caffeine").waitForExistence(timeout: 3))
        snap("22 Plan editing")
        app.buttons["Done editing Caffeine"].tap()

        // Race details open the questions and come back.
        app.swipeUp()
        app.buttons["Edit race details"].tap()
        XCTAssertTrue(app.staticTexts["What's the race?"].waitForExistence(timeout: 5))
        for _ in 1...4 { app.buttons["Next"].tap() }
        app.buttons["Back to the plan"].tap()
        app.buttons["Looks right"].tap()

        XCTAssertTrue(app.buttons["Start race"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("Nothing to take on loop 1").exists)
        snap("23 Start")
        app.buttons["Start race"].tap()
        // It's planned for tomorrow, so the app checks first.
        app.buttons["Not yet"].tap()
        app.buttons["Start race"].tap()
        app.buttons["Start now"].tap()
        XCTAssertTrue(app.buttons["Fix start time"].waitForExistence(timeout: 5))
        snap("24 Under way")

        app.terminate()
        app.launchArguments = ["-atNight"]
        app.launch()
        XCTAssertTrue(app.buttons["Fix start time"].waitForExistence(timeout: 10), "The race is still going after reopening")
        snap("26 Night")
        app.buttons["See or change the plan"].tap()
        app.buttons["Edit Goals per loop"].tap()
        app.buttons["Less: Carbs, g"].tap()
        XCTAssertFalse(app.buttons["Edit race details"].exists, "Race details are fixed once it starts")
        app.buttons["Save changes"].tap()
        XCTAssertTrue(text("75 g carbs, 500 mg sodium").waitForExistence(timeout: 5))

        app.buttons["Fix start time"].tap()
        snap("25 Fix start")
        app.buttons["The race hasn't started"].tap()
        XCTAssertTrue(app.buttons["Start race"].waitForExistence(timeout: 5))
    }

    func testTypingEditingAndDeletingFoods() {
        app.launchArguments = ["-startFresh", "-startAtFoods"]
        app.launch()
        XCTAssertTrue(app.buttons["Add a food"].waitForExistence(timeout: 10))
        addBanana()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Banana' AND label CONTAINS '27 g carbs'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Add caffeine so it can be suggested"), "Missing caffeine is never treated as 0")

        row.tap()
        app.textFields["Caffeine, mg"].tap()
        app.textFields["Caffeine, mg"].typeText("0")
        snap("10 Edit food")
        // Save with the keyboard still open: the last number must not be lost.
        app.buttons["Save food"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse(row.label.contains("so it can be suggested"))

        app.buttons["Favorite: Banana"].tap()
        XCTAssertTrue(app.buttons["Favorite: Banana"].isSelected)
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["Favorite: Banana"].waitForExistence(timeout: 10), "Foods are kept after closing the app")
        XCTAssertTrue(app.buttons["Favorite: Banana"].isSelected)

        row.tap()
        app.swipeUp()
        app.buttons["Delete food"].tap()
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["What are you fueling with?"].waitForExistence(timeout: 5))
        XCTAssertFalse(row.exists)
    }

    /// Needs internet: uses the real food database.
    func testBarcodeLookup() {
        app.launchArguments = ["-startFresh", "-startAtFoods"]
        app.launch()
        app.buttons["Add a food"].tap()
        snap("11 Add a food")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Scan the barcode'")).firstMatch.tap()
        type("123", into: "Barcode number")
        app.buttons["Look it up"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'look right'")).firstMatch.waitForExistence(timeout: 3))
        type(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3) + "0850046337598", into: "Barcode number")
        app.buttons["Look it up"].tap()
        XCTAssertTrue(app.textFields["Carbs, g"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.textFields["Carbs, g"].value as? String, "24")
        XCTAssertEqual(app.textFields["Sodium, mg"].value as? String, "110")
        snap("12 Check the label")
        app.buttons["Save food"].tap()
        XCTAssertTrue(app.buttons["Favorite: BPN GO Gel"].waitForExistence(timeout: 5))
        snap("13 Foods")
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
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        snap("6 Reminder")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["What are you fueling with?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Next"].isEnabled, "The plan needs at least one food")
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
        app.buttons["Back"].tap()
        app.buttons["Back"].tap()
        app.buttons["I'm racing"].tap()
        XCTAssertEqual(app.textFields["Race name"].value as? String, "River 50", "Going back to Welcome keeps the answers")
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
        addBanana()
        app.buttons["Next"].tap()
        type("60", into: "Carbs, g")
        type("400", into: "Sodium, mg")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.buttons["No caffeine"].waitForExistence(timeout: 5))
        app.buttons["No caffeine"].tap()
        app.buttons["See my plan"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Phoenix'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '7:00'")).firstMatch.exists, "Shown in the race's own time")
        snap("9 Town saved")
    }

    /// The first screen and setup follow the time of day.
    func testOpeningColors() {
        for (i, time) in ["-atSunrise", "-atDay", "-atDusk", "-atNight"].enumerated() {
            app.launchArguments = ["-startFresh", time]
            app.launch()
            XCTAssertTrue(app.buttons["I'm racing"].waitForExistence(timeout: 10))
            let picture = time == "-atNight" ? "A runner on a trail in front of the moon" : "A runner on a trail in front of the sun"
            if time != "-atDusk" { XCTAssertTrue(app.images[picture].exists, time) }
            snap("8\(i) Opening")
        }
        app.buttons["I'm racing"].tap()
        XCTAssertTrue(app.staticTexts["What's the race?"].waitForExistence(timeout: 5))
        snap("84 Setup at night")
        // No test clock: the real one.
        app.launchArguments = ["-startFresh"]
        app.launch()
        XCTAssertTrue(app.buttons["I'm racing"].waitForExistence(timeout: 10))
        snap("85 Opening now")
        app.launchArguments = ["-startFresh", "-startAtFoods", "-atNight"]
        app.launch()
        sleep(1)
        snap("86 Foods at night")
    }

    /// Typing part of a known race offers it; tapping it fills in the name.
    func testPickingARaceFromTheList() {
        app.launchArguments = ["-startFresh"]
        app.launch()
        XCTAssertTrue(app.buttons["I'm racing"].waitForExistence(timeout: 10))
        app.buttons["I'm racing"].tap()
        type("leadville", into: "Race name")
        XCTAssertTrue(app.staticTexts["Leadville Trail 100 Run"].waitForExistence(timeout: 5))
        snap("90 Race list")
        app.staticTexts["Leadville Trail 100 Run"].tap()
        XCTAssertEqual(app.textFields["Race name"].value as? String, "Leadville Trail 100 Run")
        XCTAssertFalse(app.staticTexts["Tap your race to fill in the details, or keep typing if it isn't here."].exists)
    }
}
