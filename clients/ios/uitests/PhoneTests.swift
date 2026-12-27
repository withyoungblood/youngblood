// Uses a generated app the way a person does, in the simulator. `bin/test-iphone` starts it.
//
// The words are those of clients/shared/screen.blood. Every failure leaves a picture and the names that VoiceOver finds, as
// failed-N.jpg and failed-N.txt, and the test goes on, because each run on a Mac is slow and should tell all there is.
import XCTest

final class PhoneTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.example.bookshelf")
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let server = URL(string: "http://localhost:12080/api/v1/")!
    let email = "ada@example.com", password = "longpassword"
    var failures = 0
    var isRecording = false

    /// One thing that is wrong can make all that follows fail, which shouldn't take the whole time that a run has.
    var patience: TimeInterval { failures < 5 ? 10 : 2 }

    override func setUp() { continueAfterFailure = true }

    override func record(_ issue: XCTIssue) {
        super.record(issue)
        if isRecording { return } // looking at an app that has stopped fails too
        isRecording = true
        defer { isRecording = false }
        failures += 1
        if failures > 6 { return }
        picture("failed-\(failures)")
        let tree = app.state == .notRunning ? "The app isn't running." : app.debugDescription
        save(Data("\(issue.compactDescription)\n\(tree)\n".utf8), "failed-\(failures).txt")
    }

    func save(_ data: Data?, _ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["PICTURES"] else { return }
        try? data?.write(to: URL(fileURLWithPath: "\(folder)/\(name)"))
    }

    func picture(_ name: String) {
        save(XCUIScreen.main.screenshot().image.jpegData(compressionQuality: 0.6), "\(name).jpg")
    }

    // Finding things.

    /// SwiftUI joins the texts of a row with commas, so a button for Due can be called "Due, Add date".
    func named(_ name: String) -> NSPredicate { NSPredicate(format: "label == %@ OR label BEGINSWITH %@", name, name + ",") }

    func until(_ seconds: TimeInterval, _ check: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !check() {
            if Date() > end { return false }
            usleep(200_000)
        }
        return true
    }

    /// Whether a tap would reach it. The keyboard and the words above it can cover the lower part of a form.
    func isClear(_ it: XCUIElement) -> Bool {
        if !it.exists || !it.isHittable { return false }
        let keyboard = app.keyboards.firstMatch
        return !keyboard.exists || it.frame.midY < keyboard.frame.minY - 50 || it.frame.minY > keyboard.frame.maxY
    }

    func scroll(_ from: CGFloat, _ to: CGFloat) {
        // On the labels, because the controls are on the right.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: from))
        start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: to)))
        usleep(500_000)
    }

    /// The first of these that can be touched, after scrolling to it if needed. A list only has the rows that are in sight.
    func reach(_ what: String, _ queries: [XCUIElementQuery], _ line: UInt) -> XCUIElement? {
        func pick() -> XCUIElement? {
            let found = queries.flatMap { $0.allElementsBoundByIndex }
            return found.first(where: { isClear($0) }) ?? found.first(where: { $0.exists })
        }
        _ = until(min(patience, 5)) { pick() != nil }
        for _ in 0..<3 {
            if let it = pick(), isClear(it) { return it }
            scroll(0.45, 0.25)
        }
        for _ in 0..<4 {
            if let it = pick() { return it }
            scroll(0.3, 0.5)
        }
        refuseToSavePassword(1)
        if let it = pick() { return it }
        XCTFail("there is no \(what)", line: line)
        return nil
    }

    func touch(_ it: XCUIElement?, _ x: CGFloat = 0.5) {
        it?.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
        usleep(500_000)
    }

    func press(_ name: String, _ line: UInt = #line) {
        touch(reach("button \(name)", [app.buttons.matching(named(name))], line))
    }

    func show(tab name: String, _ line: UInt = #line) {
        touch(reach("tab \(name)", [app.tabBars.buttons.matching(named(name)), app.buttons.matching(named(name))], line))
        isOn(name, line)
    }

    func answer(_ question: String, _ name: String, _ shot: String, _ line: UInt = #line) {
        let alert = app.alerts.firstMatch
        XCTAssert(alert.waitForExistence(timeout: patience), "an alert asks: \(question)", line: line)
        usleep(500_000)
        picture(shot)
        XCTAssert(alert.label == question || alert.staticTexts[question].exists, "the alert asks: \(question)", line: line)
        let button = alert.buttons[name]
        if button.exists { button.tap() } else { XCTFail("the alert has no \(name)", line: line) }
        XCTAssert(until(patience) { !alert.exists }, "the alert goes away", line: line)
    }

    func field(_ name: String, _ line: UInt = #line) -> XCUIElement? {
        reach("field \(name)", [app.textFields, app.secureTextFields, app.textViews].map { $0.matching(named(name)) }, line)
    }

    /// Reads the field again until it holds this. Capitals are up to the keyboard.
    func expect(_ name: String, _ words: String, _ why: String, _ line: UInt = #line) {
        guard let it = field(name, line) else { return }
        let holds = until(3) { ((it.value as? String) ?? "").lowercased() == words.lowercased() }
        XCTAssert(holds, "\(why): \(name) holds \(String(describing: it.value)) and not \(words)", line: line)
    }

    func isOn(_ title: String, _ line: UInt = #line) {
        let bar = app.navigationBars[title], words = app.navigationBars.staticTexts[title]
        XCTAssert(until(patience) { bar.exists || words.exists }, "the screen \(title) is shown", line: line)
        usleep(500_000) // it may still slide in
    }

    func has(_ words: String) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.exists
            || app.textViews.matching(NSPredicate(format: "value CONTAINS %@", words)).firstMatch.exists
    }

    func shows(_ words: String, _ why: String, _ line: UInt = #line) {
        XCTAssert(until(patience) { has(words) }, "\(why): nothing says \(words)", line: line)
    }

    func shows(row name: String, _ why: String, _ line: UInt = #line) {
        let row = app.buttons.matching(named(name)).firstMatch
        XCTAssert(row.waitForExistence(timeout: patience), "\(why): no row is called \(name)", line: line)
    }

    /// Presses the keys on the screen, so that this also tests which keyboard a field gets, and that it has one.
    func type(_ words: String, _ line: UInt = #line) {
        let keyboard = app.keyboards.firstMatch
        guard keyboard.waitForExistence(timeout: 5) else { return XCTFail("no keyboard for \(words)", line: line) }
        sleep(1) // it may still be sliding in
        // Once per simulator, iOS explains over the keys how to slide from letter to letter.
        let introduction = app.buttons["Continue"]
        if introduction.exists {
            introduction.tap()
            sleep(1)
        }
        for c in words {
            let name = c == " " ? "space" : String(c)
            var key = keyboard.keys[name]
            if !key.exists { key = keyboard.keys[name.uppercased()] }
            if !key.exists { key = keyboard.buttons[name] }
            if !key.exists { return XCTFail("the keyboard has no key \(name)", line: line) }
            // At its place, because XCTest can think that a key is hidden, and then gives up.
            key.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    func fill(_ name: String, _ words: String, _ line: UInt = #line) {
        touch(field(name, line))
        type(words, line)
    }

    /// iOS may offer to keep the password, in the app or over it.
    func refuseToSavePassword(_ seconds: TimeInterval) {
        let offers = [app.buttons["Not Now"], springboard.buttons["Not Now"]]
        guard until(seconds, { offers.contains { $0.exists } }) else { return }
        offers.first { $0.exists }?.tap()
        usleep(500_000)
    }

    func restart(_ arguments: [String] = []) {
        app.terminate()
        app.launchArguments = arguments
        app.launch()
    }

    /// What someone else does, over the API.
    @discardableResult
    func ask(_ path: String, _ body: [String: Any], token: String? = nil, _ line: UInt = #line) -> [String: Any] {
        var request = URLRequest(url: server.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        var answer: [String: Any] = [:]
        var status = 0
        let done = expectation(description: path)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            status = (response as? HTTPURLResponse)?.statusCode ?? 0
            answer = (try? JSONSerialization.jsonObject(with: data ?? Data())) as? [String: Any] ?? [:]
            done.fulfill()
        }.resume()
        wait(for: [done], timeout: 20)
        XCTAssertEqual(status, 201, "POST \(path) answers \(answer)", line: line)
        return answer
    }

    func testABookFromStartToFinish() {
        app.launch()
        shows("Sign in to see what you keep here.", "the app starts with signing in")
        picture("01-sign-in")
        press("Create an account")
        fill("Name", "ada")
        picture("02-sign-up")
        fill("Email", email)
        expect("Email", email, "typing an email")
        picture("03-email-keyboard")
        fill("Password", password)
        XCTAssert(app.secureTextFields.firstMatch.exists, "the password is hidden")
        if let it = field("Password") { XCTAssertEqual((it.value as? String)?.count, password.count, "every character arrived") }
        picture("04-password")
        press("Create account")
        refuseToSavePassword(4)
        // Nothing below works without an account.
        guard app.tabBars.firstMatch.waitForExistence(timeout: patience) else { return XCTFail("signing up shows the tabs") }

        // The first tab, without anything in it.
        isOn("Authors")
        shows("Nothing here yet.", "an empty list says so")
        picture("05-empty-list")
        guard let token = ask("sessions", ["email": email, "password": password])["token"] as? String else { return XCTFail("no token") }
        let author = ask("authors", ["name": "Jane Austen"], token: token)["id"] as? Int ?? 0
        ask("authors", ["name": "George Eliot"], token: token)
        shows(row: "Jane Austen", "a change from elsewhere shows up")
        shows(row: "George Eliot", "and so does the next")
        picture("06-authors")
        show(tab: "Books")
        shows("Nothing here yet.", "there are no books")

        // A mistake in the form.
        press("New")
        isOn("New book")
        type("emma") // without a tap
        expect("Title", "emma", "a new form starts in its first field")
        picture("07-new-form")
        press("Save")
        shows("Enter a number for Pages.", "a form without pages says so")
        sleep(1)
        picture("08-problem")
        type("12") // without a tap
        expect("Pages", "12", "a mistake moves the keyboard to its field")
        picture("09-number-keyboard")

        // Every other control.
        let authorRow = [app.buttons.matching(named("Author")), app.popUpButtons.matching(named("Author")), app.cells.containing(named("Author"))]
        let picker = reach("menu Author", authorRow, #line)
        touch(picker)
        let option = app.buttons.matching(NSPredicate(format: "label == %@", "Jane Austen")).firstMatch
        if !option.waitForExistence(timeout: 3) { touch(picker, 0.9) }
        XCTAssert(option.waitForExistence(timeout: 3), "the menu has the authors")
        picture("10-author-menu")
        if option.exists { option.tap() }
        shows("Jane Austen", "the form shows the chosen author")

        let due = [app.buttons.matching(named("Due")), app.buttons.matching(named("Add date")), app.cells.containing(named("Due"))]
        touch(reach("button to add a date", due, #line))
        press("Remove date")
        XCTAssert(until(patience) { !app.buttons["Remove date"].exists }, "a date can be removed")
        touch(reach("button to add a date again", due, #line))
        XCTAssert(app.buttons["Remove date"].waitForExistence(timeout: patience), "a date can be added")
        XCTAssert(app.datePickers.firstMatch.exists, "the date has a date picker")
        picture("11-date")

        if let read = reach("switch Read", [app.switches.matching(named("Read"))], #line) {
            // The element is the whole row, and only the switch in it reacts.
            let inner = read.switches.firstMatch
            if inner.exists { inner.tap() } else { touch(read, 0.92) }
            XCTAssert(until(3) { app.switches.matching(named("Read")).firstMatch.value as? String == "1" }, "the switch is on")
        }

        touch(field("About"))
        if app.keyboards.firstMatch.waitForExistence(timeout: 5) { app.typeText("One line\nand another") } else { XCTFail("no keyboard for About") }
        expect("About", "One line\nand another", "a long text has lines")
        picture("12-long-text")

        press("Cancel")
        answer("This has changes that aren't saved.", "Keep editing", "13-question")
        expect("Title", "emma", "nothing is lost")
        let title = field("Title")?.value as? String ?? "Emma"
        picture("14-form")
        press("Save")

        // The new book opens.
        isOn(title)
        for words in ["12", "Jane Austen", "Yes", "One line", String(Calendar.current.component(.year, from: Date()))] {
            shows(words, "the details have every value")
        }
        shows("12 pages, read, with a date", "the app's own view has the book's values")
        shows("Progress", "and its label")
        shows("12, Yes", "a view that the app doesn't have shows them as text")
        picture("15-details")
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        isOn("Books")
        shows(row: title, "a swipe from the left edge goes back to the list")
        picture("16-back")

        // Someone else's changes show up without a touch.
        ask("books", ["title": "Persuasion", "pages": 249, "author_id": author, "is_read": false], token: token)
        shows(row: "Persuasion", "a change from elsewhere shows up")
        picture("17-live")
        scroll(0.3, 0.8)
        picture("18-refreshing")
        let spinning = app.activityIndicators.matching(NSPredicate(format: "label == %@", "In progress"))
        XCTAssert(until(patience) { spinning.count == 0 }, "pulling the list down ends")
        shows(row: "Persuasion", "and leaves the list")
        XCUIDevice.shared.press(.home)
        sleep(2)
        ask("books", ["title": "Middlemarch", "pages": 880, "is_read": false], token: token)
        app.activate()
        shows(row: "Middlemarch", "a change from the time in the background shows up")

        // Edit and delete.
        press(title)
        isOn(title)
        press("Edit")
        isOn("Edit book")
        fill("Pages", "5")
        let pages = field("Pages")?.value as? String ?? ""
        XCTAssert(pages.count == 3 && pages.contains("5"), "Pages holds \(pages), which was 12 and got a 5")
        picture("19-edit")
        press("Save")
        isOn(title)
        shows(pages, "the details have the change")
        shows("\(pages) pages, read", "and so does the app's own view")
        press("Delete")
        answer("Delete this book? This can't be undone.", "Keep it", "20-delete")
        isOn(title)
        press("Delete")
        answer("Delete this book? This can't be undone.", "Delete", "21-delete-again")
        isOn("Books")
        XCTAssert(until(patience) { !app.buttons.matching(named(title)).firstMatch.exists }, "the book is gone")
        shows(row: "Persuasion", "and the others are not")
        press("Persuasion")
        shows("249 pages, unread, whenever", "the app's own view knows that there is no date")
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        isOn("Books")
        picture("22-deleted")

        // Large text, for someone to look at.
        restart(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: patience), "the session outlives the app")
        show(tab: "Books")
        shows(row: "Persuasion", "the books are there again")
        picture("23-large-list")
        press("New")
        isOn("New book")
        sleep(1)
        picture("24-large-form")

        restart()
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: patience), "the session is still there")
        show(tab: "Account")
        shows(email, "the account has the email")
        picture("25-account")
        press("Sign out")
        let signIn = app.buttons["Sign in"]
        XCTAssert(signIn.waitForExistence(timeout: patience), "signing out shows the sign-in form")
        picture("26-signed-out")
        restart()
        XCTAssert(signIn.waitForExistence(timeout: patience), "and it stays that way")
        XCTAssert(!app.tabBars.firstMatch.exists, "without the tabs")
    }
}
