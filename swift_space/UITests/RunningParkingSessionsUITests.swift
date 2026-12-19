import XCTest

final class RunningParkingSessionsUITests: XCTestCase {
    /// Übersicht der laufenden Parkvorgänge: Anzahl, Details und Durchblättern wie im Web-Portal.
    @MainActor func testRunningParkingSessionsOverview() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoLoggedIn", "-tabDashboard"]
        app.launch()

        XCTAssertTrue(app.staticTexts["2 laufende Parkvorgänge"].waitForExistence(timeout: 15), "Überschrift mit Anzahl")
        XCTAssertTrue(app.staticTexts["1 / 2"].exists, "Zähler im Durchblättern")
        XCTAssertTrue(app.staticTexts["Parken nach Zeit"].exists, "Parkart des ersten Vorgangs")
        XCTAssertTrue(app.staticTexts["Einfahrt"].exists, "Einfahrtszeit")

        app.buttons["Nächster Parkvorgang"].tap()
        XCTAssertTrue(app.staticTexts["Parken mit Dauerparkvertrag"].waitForExistence(timeout: 5), "zweiter Vorgang")
        XCTAssertTrue(app.staticTexts["2 / 2"].exists)

        app.buttons["Vorheriger Parkvorgang"].tap()
        XCTAssertTrue(app.staticTexts["Parken nach Zeit"].waitForExistence(timeout: 5), "zurück zum ersten Vorgang")
        XCTAssertTrue(app.staticTexts["1 / 2"].exists)
    }
}
