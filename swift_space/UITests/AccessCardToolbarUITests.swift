import XCTest

final class AccessCardToolbarUITests: XCTestCase {
    /// Die Dauerkarte (QR-Code) ist oben links in jedem Tab erreichbar und öffnet die Zutrittskarte.
    @MainActor func testDauerkarteAvailableInEveryTab() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoLoggedIn"]
        app.launch()

        let cardButton = app.buttons["Dauerkarte"]
        XCTAssertTrue(cardButton.waitForExistence(timeout: 15), "Dauerkarte oben links auf Garagen")

        for tab in ["Übersicht", "Fahrzeuge", "Rechnungen", "Konto"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(cardButton.waitForExistence(timeout: 10), "Dauerkarte oben links auf \(tab)")
        }

        cardButton.tap()
        XCTAssertTrue(app.navigationBars["Zutrittskarte"].waitForExistence(timeout: 10), "Zutrittskarte öffnet sich")
        app.buttons["Fertig"].tap()
        XCTAssertTrue(app.navigationBars["Zutrittskarte"].waitForNonExistence(timeout: 5), "Zutrittskarte schließt")
    }
}
