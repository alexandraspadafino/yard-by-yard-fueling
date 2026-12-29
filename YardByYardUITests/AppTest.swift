import XCTest

/// What every test here shares.
class AppTest: XCTestCase {
    let app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    /// The intro is skipped, except where it's what's being tested.
    func open(_ arguments: String..., intro: Bool = false) {
        app.launchArguments = arguments + (intro ? [] : ["-skipIntro"])
        app.launch()
    }

    /// Closes the app and opens it again with everything it saved.
    func reopen(_ arguments: String...) {
        app.terminate()
        app.launchArguments = arguments + ["-skipIntro"]
        app.launch()
    }

    func snap(_ name: String) {
        usleep(600_000) // Lets a tapped button finish fading back in.
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func text(_ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    func see(_ part: String, _ why: String = "", line: UInt = #line) {
        XCTAssertTrue(text(part).waitForExistence(timeout: 10), "\(part). \(why)", line: line)
    }

    func button(_ start: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch }

    /// Buttons pinned to the bottom of a page. Anything else that low is behind them, whatever XCTest says.
    private static let pinned = ["Next", "Done", "Back to the plan", "See my plan", "Save", "Save food", "Save my plan", "Save changes", "Cancel", "Start race", "Search", "Add 1", "New race",
                                 "Continue", "Athlete", "Already back", "Log these", "Log tab", "Foods tab", "Race tab", "Settings tab", "I'm racing", "Profile", "Account", "My races"]

    private func reveal(_ found: XCUIElement) {
        let low = app.frame.height * 0.76
        for _ in 0..<5 where !found.isHittable || found.frame.maxY > low {
            let before = found.frame
            app.swipeUp(velocity: .slow)
            if found.exists, found.frame == before { break }
        }
    }

    /// Scrolls down to it when needed.
    func tap(_ name: String, line: UInt = #line) {
        let found = app.buttons[name].firstMatch
        if !found.waitForExistence(timeout: 10) { snap("Missing \(name)"); XCTFail(name, line: line); return }
        if !Self.pinned.contains(where: name.hasPrefix) || !found.isHittable { reveal(found) }
        found.tap()
    }

    func type(_ text: String, into field: String, line: UInt = #line) {
        let box = app.textFields[field].firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10), field, line: line)
        reveal(box)
        // At the right edge, so the cursor goes after anything already there.
        box.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        box.typeText(text)
        // The app's Done button, not the keyboard's own "done" key.
        let done = app.buttons.matching(NSPredicate(format: "label == 'Done'")).firstMatch
        if done.exists { done.tap() }
    }

    /// The Race tab has a scroll view only when nothing else fits.
    func seeNoScrolling(line: UInt = #line) { XCTAssertEqual(app.scrollViews.count, 0, "The Race page fits on the screen", line: line) }

    func menu(_ item: String) {
        tap("More options")
        tap(item)
    }

    /// The page ignores taps for its first half second.
    func athleteIsIn() {
        tap("Athlete is in")
        XCTAssertTrue(app.buttons["Let me pick"].waitForExistence(timeout: 10))
        sleep(1)
    }
}
