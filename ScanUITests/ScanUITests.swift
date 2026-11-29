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

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
