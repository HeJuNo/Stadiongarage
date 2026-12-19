import XCTest

final class ParkingLogUITests: XCTestCase {
    /// Lokales Parkvorgangs-Log listet laufende und beendete Vorgänge.
    @MainActor func testParkingLogListsOpenAndEndedSessions() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoLoggedIn", "-tabDashboard"]
        app.launch()

        let link = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Alle Parkvorgänge")).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 15), "Link zur Parkvorgangsliste")
        link.tap()

        XCTAssertTrue(app.navigationBars["Parkvorgänge"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Laufend"].waitForExistence(timeout: 5), "laufende Vorgänge")
        XCTAssertTrue(app.staticTexts["Beendet"].exists, "beendete Vorgänge")
        XCTAssertTrue(app.staticTexts["Stadiongarage - Merkur Arena"].exists)
        XCTAssertTrue(app.staticTexts["Parken mit Dauerparkvertrag"].exists)
        XCTAssertTrue(app.staticTexts["Parken nach Zeit"].exists)
        let exit = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Ausfahrt:")).firstMatch
        XCTAssertTrue(exit.exists, "beendeter Vorgang mit Ausfahrtszeit")
    }
}
