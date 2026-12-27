// Adds an item the way a person does, in the simulator. `bin/test-checklist-iphone` starts it.
import XCTest

final class ChecklistTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.example.checklist")

    override func setUp() { continueAfterFailure = false }

    override func record(_ issue: XCTIssue) {
        if app.state != .notRunning { picture("failed") }
        super.record(issue)
    }

    func picture(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["PICTURES"] else { return }
        try? XCUIScreen.main.screenshot().image.jpegData(compressionQuality: 0.6)?.write(to: URL(fileURLWithPath: "\(folder)/\(name).jpg"))
    }

    /// SwiftUI joins the texts of a row with commas, such as "Due, Add date".
    func named(_ name: String) -> NSPredicate { NSPredicate(format: "label == %@ OR label BEGINSWITH %@", name, name + ",") }

    func button(_ name: String) -> XCUIElement { app.buttons.matching(named(name)).firstMatch }

    func press(_ name: String, _ line: UInt = #line) {
        XCTAssert(button(name).waitForExistence(timeout: 10), "there is a button \(name)", line: line)
        button(name).tap()
    }

    func shows(_ words: String, _ line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssert(found.waitForExistence(timeout: 10), "something says \(words)", line: line)
    }

    func testAnItemFromStartToFinish() {
        app.launch()
        shows("Nothing to do.")
        picture("01-empty")

        press("Add")
        shows("New item")
        press("Save")
        shows("Enter a title.")
        let title = app.textFields.matching(named("Title")).firstMatch
        XCTAssert(title.waitForExistence(timeout: 10), "there is a field Title")
        // Once per simulator, iOS explains over the keys how to slide from letter to letter.
        if app.buttons["Continue"].waitForExistence(timeout: 3) { app.buttons["Continue"].tap() }
        title.tap()
        title.typeText("Milk")
        press("Due")
        XCTAssert(app.datePickers.firstMatch.waitForExistence(timeout: 10), "the date has a date picker")
        let done = app.switches.matching(named("Done")).firstMatch
        // The element can be the whole row, and only the switch in it reacts.
        let inner = done.switches.firstMatch
        if inner.exists { inner.tap() } else { done.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
        XCTAssertEqual(done.value as? String, "1", "the switch is on")
        picture("02-form")
        press("Save")

        XCTAssert(button("Milk").waitForExistence(timeout: 10), "the list has the item")
        picture("03-list")
        press("Milk")
        shows(String(Calendar.current.component(.year, from: Date())))
        picture("04-details")

        press("Delete")
        let question = app.alerts.firstMatch
        XCTAssert(question.waitForExistence(timeout: 10), "a question comes first")
        picture("05-question")
        question.buttons["Delete"].tap()
        shows("Nothing to do.")
    }
}
