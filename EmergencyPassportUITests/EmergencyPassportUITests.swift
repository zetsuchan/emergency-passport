import XCTest

final class EmergencyPassportUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testFreshLaunchShowsPassportShellAndERMode() throws {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_IN_MEMORY_STORE")
        app.launch()

        XCTAssertTrue(app.navigationBars["Emergency Passport"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Passport"].exists)
        XCTAssertFalse(app.buttons["Detached AI Brief Tab"].exists)
        XCTAssertTrue(app.buttons["Open AI Brief"].exists)
        XCTAssertTrue(app.buttons["Open ER Mode"].exists)
        XCTAssertTrue(app.staticTexts["Critical sickle cell context, ready before the ER asks."].exists)
    }

    @MainActor
    func testCanOpenEditorAndERMode() throws {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_IN_MEMORY_STORE")
        app.launch()

        XCTAssertTrue(app.buttons["Edit Passport"].waitForExistence(timeout: 5))
        app.buttons["Edit Passport"].tap()

        XCTAssertTrue(app.navigationBars["Edit Passport"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["Baseline hemoglobin"].exists)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Open ER Mode"].waitForExistence(timeout: 5))
        app.buttons["Open ER Mode"].tap()

        XCTAssertTrue(app.navigationBars["ER Mode"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Minimum critical SCD context for emergency care."].exists)
    }

    @MainActor
    func testCanCreateCrisisLogQuickly() throws {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_IN_MEMORY_STORE")
        app.launch()

        XCTAssertTrue(app.tabBars.buttons["Crisis"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Crisis"].tap()

        XCTAssertTrue(app.buttons["Log pain now"].waitForExistence(timeout: 5))
        app.buttons["Log pain now"].tap()

        XCTAssertTrue(app.buttons["Pain severity 8"].waitForExistence(timeout: 5))
        app.buttons["Pain severity 8"].tap()
        app.buttons["Pain Location Back"].tap()
        app.buttons["Save Crisis Log"].tap()

        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["8/10"].exists)
    }

    @MainActor
    func testCanCreateRoutineMedicationAndLabReminder() throws {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_IN_MEMORY_STORE")
        app.launchArguments.append("UITEST_OPEN_ROUTINE")
        app.launch()

        XCTAssertTrue(app.navigationBars["Routine"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add hydroxyurea reminder"].waitForExistence(timeout: 5))
        app.buttons["Add hydroxyurea reminder"].tap()

        XCTAssertTrue(app.textFields["Medication name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["Medication name"].value as? String == "Hydroxyurea")
        app.navigationBars.buttons["Done"].tap()

        XCTAssertTrue(app.staticTexts["Hydroxyurea"].waitForExistence(timeout: 5))
        app.buttons["Mark Hydroxyurea Missed"].tap()
        XCTAssertTrue(app.staticTexts["1 missed reminder"].waitForExistence(timeout: 5))

        app.buttons["Add Lab Appointment"].tap()
        XCTAssertTrue(app.navigationBars["Lab Reminder"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Done"].tap()

        XCTAssertTrue(app.staticTexts["Upcoming"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCanGenerateAIBriefAndUseBoundedChat() throws {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_IN_MEMORY_STORE")
        app.launchArguments.append("UITEST_OPEN_AI_BRIEF")
        app.launch()

        XCTAssertTrue(app.navigationBars["AI Brief"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Generate ER brief"].waitForExistence(timeout: 5))
        app.buttons["Generate ER brief"].tap()

        XCTAssertTrue(app.navigationBars["AI Draft"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ER brief"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["AI brief content"].exists)
        app.navigationBars["AI Draft"].buttons["Done"].tap()

        let chatInput = app.textFields["AI chat input"]
        for _ in 0..<4 where !chatInput.isHittable {
            app.swipeUp()
        }

        XCTAssertTrue(chatInput.waitForExistence(timeout: 5))
        chatInput.tap()
        chatInput.typeText("Should I go to the ER?")
        app.buttons["Send AI chat"].tap()

        XCTAssertTrue(app.descendants(matching: .any)["AI assistant message"].waitForExistence(timeout: 5))
    }
}
