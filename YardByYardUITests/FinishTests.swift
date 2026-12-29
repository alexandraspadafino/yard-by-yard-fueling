import XCTest

/// Fixing the log, finishing, and reminders.
final class FinishTests: AppTest {
    private func confirmEnd() { app.buttons.matching(NSPredicate(format: "label == 'End race'")).allElementsBoundByIndex.last { $0.isHittable }!.tap() }

    func testFixingTheLogAndFinishing() {
        open("-startFresh", "-startAtRace")
        athleteIsIn()
        tap("Log food"); tap("Log bottle"); tap("Log scheduled")
        tap("Done")
        tap("Log tab")
        see("Loop 2")
        see("Plus 25 g in the bottle")
        tap("Edit loop 1")
        tap("Add food or drink")
        tap("More: Banana"); tap("More: Banana")
        see("Loop total: 54 g carbs")
        tap("Log these")
        let bananas = button("2\u{a0}×\u{a0}Banana")
        XCTAssertTrue(bananas.waitForExistence(timeout: 5), "Loop 1 can be logged too")
        for _ in 0..<4 where !bananas.isHittable { app.swipeUp(velocity: .slow) }
        bananas.tap()
        tap("Half")
        tap("Save")
        XCTAssertTrue(bananas.waitForNonExistence(timeout: 5))
        tap("Done editing")
        for _ in 0..<3 { app.swipeDown() }
        tap("Chart")
        see("goal 75")
        snap("60 Chart")

        tap("Settings tab")
        tap("Always night")
        snap("61 Settings")
        tap("Always day")
        tap("End race")
        see("come in from 1 loop")
        tap("Keep going")
        tap("End race")
        XCTAssertEqual(app.textFields["Distance covered, miles"].value as? String, "4.17")
        confirmEnd()
        see("Well done, Alex!")
        see("Carb goal met on 1 of 1 loop")
        snap("62 Summary")
        menu("The race isn't over")
        tap("Settings tab")
        tap("End race")
        XCTAssertTrue(app.textFields["Distance covered, miles"].waitForExistence(timeout: 5))
        confirmEnd()
        see("Well done, Alex!")
        tap("Done")
        see("My races")
        see("1 loop, 4.2 miles")
        snap("63 My races")

        reopen()
        tap("My races")
        text("Pine Hollow Backyard").tap()
        see("Well done, Alex!")
        tap("Done")
        // A new race starts from the last one's goals and offers its foods.
        tap("New race")
        type("Second Try", into: "Race name")
        tap("Next"); tap("Backyard"); tap("Next")
        tap("Add from past races")
        button("Banana").tap()
        tap("Add 1")
        tap("Next")
        XCTAssertEqual(app.textFields["Carbs, g"].value as? String, "75")
    }

    func testLongRace() {
        open("-startFresh", "-startAtRace", "-longRace")
        see("Loop 27 closes in")
        snap("64 Loop 27")
        tap("Log tab")
        see("Loop 27")
        snap("65 Long log")
        tap("Chart")
        see("Loop 27: ")
        tap("Calories")
        see("Loop 27: Not listed")
        tap("Settings tab")
        tap("End race")
        see("come in from 26 loops")
        confirmEnd()
        see("Well done, Alex!")
        snap("66 Long summary")
    }

    /// Waits for real alerts from iOS, with the app open and then closed.
    func testReminder() {
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        open("-startFresh", "-startAtRace", "-quickReminder")
        athleteIsIn()
        tap("Done")
        tap("Settings tab")
        tap("1 hour")
        if phone.buttons["Allow"].waitForExistence(timeout: 3) { phone.buttons["Allow"].tap() }
        let alert = phone.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Nothing logged for'")).firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 25), "Alerts while the app is open")
        XCUIDevice.shared.press(.home)
        app.terminate()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 15))
        XCTAssertTrue(alert.waitForExistence(timeout: 25), "Alerts while the app is closed")
        // Off means off.
        reopen("-quickReminder")
        tap("Settings tab")
        tap("Off")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 15))
        XCTAssertFalse(alert.waitForExistence(timeout: 14))
    }
}
