import XCTest

final class ContractPlatesUITests: XCTestCase {
    /// Kennzeichen im Vertrag hinzufügen, aktivieren, speichern – muss erhalten bleiben.
    @MainActor func testAddedPlateIsActiveAndPersists() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoLoggedIn", "-tabDashboard", "-showPlates"]
        app.launch()

        let addPlate = app.buttons["Kennzeichen hinzufügen"]
        XCTAssertTrue(addPlate.waitForExistence(timeout: 10), "Kennzeichen-Sheet ist offen")
        addPlate.tap()

        let district = app.textFields["Bezirk (z. B. G)"]
        XCTAssertTrue(district.waitForExistence(timeout: 5))
        district.tap()
        district.typeText("G")
        let number = app.textFields["Nummer (z. B. 121YK)"]
        number.tap()
        number.typeText("TST1")
        app.buttons["Hinzufügen"].tap()

        let newToggle = app.switches["Berechtigt: G TST1"]
        XCTAssertTrue(newToggle.waitForExistence(timeout: 5), "neues Kennzeichen wird gelistet")
        XCTAssertEqual(newToggle.value as? String, "1", "neues Kennzeichen ist aktiv")
        XCTAssertTrue(newToggle.isEnabled, "neues Kennzeichen kann aktiviert werden")

        app.buttons["Speichern"].tap()
        XCTAssertTrue(app.buttons["Speichern"].waitForNonExistence(timeout: 5), "Sheet schließt nach Speichern")

        let savedBadge = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Kennzeichen G TST1, Land A")).firstMatch
        XCTAssertTrue(savedBadge.waitForExistence(timeout: 5), "neues Kennzeichen ist nach Speichern im Vertrag erhalten")
    }
}
