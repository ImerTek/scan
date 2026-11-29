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

    /// Walks the Phase 1 flow in the Simulator: scan a sample, see its pages,
    /// reach the share button.
    @MainActor
    func testScanningASampleOffersThePDFToShare() throws {
        let app = XCUIApplication()
        app.launch()

        app.buttons["Scan Document"].tap()

        // The Simulator has no document camera, so the substitute scanner offers samples.
        let sample = app.buttons["Two-Page Letter, Two pages"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5), "the substitute scanner's samples are missing")
        sample.tap()

        let share = app.buttons["Share PDF"]
        XCTAssertTrue(share.waitForExistence(timeout: 60), "the PDF never became ready to share")
        XCTAssertTrue(app.buttons["Page 1"].exists)
        XCTAssertTrue(app.buttons["Page 2"].exists)
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
