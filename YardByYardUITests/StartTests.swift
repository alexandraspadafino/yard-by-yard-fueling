import XCTest

/// Signing in, the profile and the race questions.
final class StartTests: AppTest {
    /// Through sign-in and the five profile pages, to the first race question.
    private func fillInProfile() {
        tap("Continue without an account")
        tap("I'm racing")
        see("About you")
        XCTAssertFalse(app.buttons["Next"].isEnabled, "A name is needed")
        type("Robin", into: "Name")
        XCTAssertFalse(app.buttons["Next"].isEnabled, "Date of birth and weight are needed too")
        tap("Month"); app.buttons["March"].firstMatch.tap()
        tap("Day"); app.buttons["4"].firstMatch.tap()
        tap("Year"); app.buttons[String(Calendar.current.component(.year, from: .now) - 12)].firstMatch.tap()
        type("150", into: "Body weight")
        XCTAssertTrue(app.buttons["Next"].isEnabled)
        tap("Next")
        see("Allergies and diet")
        XCTAssertFalse(app.buttons["Next"].isEnabled, "Allergies have to be answered")
        tap("Peanuts")
        type("Kiwi", into: "Food allergies: Another allergy")
        snap("03 Allergies")
        tap("Next")
        see("Health")
        snap("04 Health")
        tap("Next")
        see("Stomach and caffeine")
        snap("05 Stomach")
        tap("Next")
        see("Favorites")
        tap("Salty")
        snap("06 Favorites")
        tap("Done")
        see("Tell us about your race")
    }

    func testFirstRunToFoods() {
        open("-startFresh", intro: true)
        XCTAssertTrue(app.buttons["Continue without an account"].waitForExistence(timeout: 15))
        sleep(5) // The launch animation takes the first tap.
        snap("01 Sign in")
        fillInProfile()
        see("Allergies: Peanuts and Kiwi", "What was typed is kept with what was tapped")
        XCTAssertFalse(app.buttons["Next"].isEnabled, "The race needs a name")
        type("Pine Hollow Backyard", into: "Race name")
        snap("07 Race details")
        tap("Next")
        see("What kind of race?")
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        tap("Backyard")
        see("Finish each loop within the hour to stay in.")
        XCTAssertTrue(app.buttons["45 min"].isSelected)
        snap("08 Backyard")

        reopen()
        see("Continue Pine Hollow Backyard", "The setup is offered on Home")
        snap("02 Home")
        tap("Continue Pine Hollow Backyard")
        see("What kind of race?", "Closing the app halfway keeps every answer")
        XCTAssertTrue(app.buttons["Backyard"].isSelected)
        tap("Home")
        tap("Continue Pine Hollow Backyard")
        tap("Next")
        see("What are you fueling with?", "A backyard skips the tracking question")
        XCTAssertFalse(app.buttons["Next"].isEnabled, "The plan needs at least one food")
    }

    /// The first tap after the intro used to be ignored.
    func testOneTapIsEnoughAfterTheIntro() {
        let button = app.buttons["Continue without an account"]
        for way in ["skipped", "watched", "read by VoiceOver meanwhile"] {
            open("-startFresh", intro: true)
            if way == "skipped" { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
            if way.hasPrefix("read") { _ = button.waitForExistence(timeout: 15) }
            sleep(5)
            button.tap()
            XCTAssertTrue(app.buttons["I'm racing"].waitForExistence(timeout: 5), way)
        }
    }

    func testProfileFromHomeAndForOneRace() {
        open("-startFresh")
        fillInProfile()
        tap("Change your profile for this race")
        type(" J", into: "Name")
        tap("Next"); tap("Next"); tap("Next"); tap("Next"); tap("Save")
        see("Robin J")
        tap("Home")
        tap("Profile")
        see("About you")
        XCTAssertEqual(app.textFields["Name"].value as? String, "Robin", "A change for one race stays with that race")
        tap("Home")
        tap("Account")
        see("No account")
        snap("09 Account")
        tap("Back")
        see("I'm crewing")
    }

    func testDistanceRaceInKilometers() {
        open("-startFresh")
        fillInProfile()
        type("River 50", into: "Race name")
        tap("Next")
        tap("Distance")
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        tap("50K")
        XCTAssertTrue(app.buttons["Next"].isEnabled)
        tap("Other")
        type(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "50", into: "Race, miles")
        type("14", into: "Cut-off, hours")
        tap("Kilometers")
        XCTAssertEqual(app.textFields["Race, km"].value as? String, "80.47")
        snap("10 Distance")
        tap("Next")
        see("How do you want to track?")
        XCTAssertFalse(button("By loop").exists, "There are no loops")
        XCTAssertTrue(button("By aid station").isSelected)
        snap("11 Tracking")
        tap("Back")
        tap("Fixed time")
        tap("24 hours")
        XCTAssertFalse(app.buttons["Next"].isEnabled, "A fixed-time race needs its loop")
        type("2", into: "How far is each loop? (km)")
        tap("Next")
        XCTAssertTrue(button("By loop").isSelected)
    }

    /// Needs internet: the town is looked up with Apple Maps.
    func testTownSetsTheTimeZone() {
        open("-startFresh")
        fillInProfile()
        type("Desert Loop", into: "Race name")
        type("Phoenix, Arizona", into: "Town")
        tap("Next")
        tap("Backyard")
        tap("Next")
        tap("Add food or supplement"); tap("Type it in")
        type("Banana", into: "Name")
        type("27", into: "Carbs, g"); type("1", into: "Sodium, mg"); type("105", into: "Calories")
        tap("Save food")
        tap("Next")
        type("60", into: "Carbs, g")
        type("400", into: "Sodium, mg")
        tap("Next")
        tap("See my plan")
        see("Phoenix")
        see("7:00", "Shown in the race's own time")
        see("Dietary restrictions, Medical conditions", "What was skipped is listed")
        snap("12 Plan with skipped answers")
    }
}
