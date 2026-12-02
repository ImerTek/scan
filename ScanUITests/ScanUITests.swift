//
//  ScanUITests.swift
//  ScanUITests
//
//  Created by Curtis Williams on 2026-11-29.
//

import XCTest

final class ScanUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The app with an empty, temporary library, so runs don't pile up scans.
    private func launchWithEmptyLibrary() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-temporaryLibrary")
        app.launch()
        return app
    }

    /// Walks the library flow in the Simulator: scan a sample, land on its
    /// pages and share button, then find it in the library by its text.
    @MainActor
    func testScanningASampleKeepsItInTheLibrary() throws {
        let app = launchWithEmptyLibrary()

        app.buttons["Scan Document"].tap()

        // The Simulator has no document camera, so the substitute scanner offers samples.
        let sample = app.buttons["Two-Page Letter, Two pages"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5), "the substitute scanner's samples are missing")
        sample.tap()

        let share = app.buttons["Share PDF"]
        XCTAssertTrue(share.waitForExistence(timeout: 60), "the scan never opened")
        XCTAssertTrue(app.buttons["Page 1"].exists)
        XCTAssertTrue(app.buttons["Page 2"].exists)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Scan '")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the scan is missing from the library")

        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) {
            // On iPhone the search field can start folded into a toolbar button.
            app.buttons["Search"].firstMatch.tap()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 5), "no search field")
        search.tap()
        search.typeText("lantern")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "searching the scan's text doesn't find it")

        search.typeText("zebra")
        XCTAssertTrue(app.staticTexts["No Results for “lanternzebra”"].waitForExistence(timeout: 5)
                      || !row.exists, "a search that matches nothing still shows the scan")
    }

    /// Edits a scan's pages: turns one, deletes another, and leaves edit mode
    /// with one page left.
    @MainActor
    func testEditingPages() throws {
        let app = launchWithEmptyLibrary()

        app.buttons["Scan Document"].tap()
        let sample = app.buttons["Two-Page Letter, Two pages"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5), "the substitute scanner's samples are missing")
        sample.tap()
        XCTAssertTrue(app.buttons["Share PDF"].waitForExistence(timeout: 60), "the scan never opened")

        app.buttons["Edit"].tap()
        let rotate = app.buttons["Rotate Right"].firstMatch
        XCTAssertTrue(rotate.waitForExistence(timeout: 5), "edit mode shows no page controls")
        XCTAssertFalse(app.buttons["Share PDF"].exists, "sharing should wait until editing is done")
        rotate.tap()

        let secondPage = app.cells.containing(.staticText, identifier: "Page 2").firstMatch
        XCTAssertTrue(secondPage.exists)
        // The edit-mode minus control isn't an accessibility element, so tap
        // where it sits, at the row's leading edge.
        secondPage.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
        let delete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "no delete button for page 2")
        delete.tap()
        XCTAssertFalse(app.staticTexts["Page 2"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["A scan keeps at least one page. To remove it, delete the scan."].exists)

        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Share PDF"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Page 1"].exists)
        XCTAssertFalse(app.buttons["Page 2"].exists)
    }

    /// Opens a page in the viewer, zooms in, and fits it again.
    @MainActor
    func testViewingAPage() throws {
        let app = launchWithEmptyLibrary()

        app.buttons["Scan Document"].tap()
        let sample = app.buttons["Two-Page Letter, Two pages"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5), "the substitute scanner's samples are missing")
        sample.tap()
        XCTAssertTrue(app.buttons["Share PDF"].waitForExistence(timeout: 60), "the scan never opened")

        app.buttons["Page 1"].firstMatch.tap()
        let viewer = app.navigationBars["Page 1"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 10), "the page viewer never opened")
        let pageText = app.textViews.firstMatch
        XCTAssertTrue(pageText.waitForExistence(timeout: 5))
        XCTAssertTrue((pageText.value as? String)?.contains("Fernhollow") == true, "the page's text layer isn't there")
        let fit = app.buttons["Fit Page"]
        XCTAssertFalse(fit.exists, "a page that fits needs no Fit Page button")

        app.windows.firstMatch.pinch(withScale: 3, velocity: 2)
        XCTAssertTrue(fit.waitForExistence(timeout: 5), "zooming in should offer Fit Page")
        fit.tap()
        XCTAssertFalse(fit.waitForExistence(timeout: 2), "Fit Page should go once the page fits")

        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Share PDF"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
