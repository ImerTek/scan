//
//  ScreenshotTests.swift
//  ScanUITests
//

import XCTest

/// Captures the screens for the App Store. Skipped unless it's asked for;
/// `scripts/app-store-screenshots.sh` runs it and adds the captions.
final class ScreenshotTests: XCTestCase {

    @MainActor
    func testCaptureScreens() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CAPTURE_SCREENSHOTS"] == "1",
                          "run scripts/app-store-screenshots.sh to take the screenshots")
        continueAfterFailure = false

        let app = XCUIApplication()
        app.launchArguments = ["-sampleLibrary", "-AppleLanguages", "(en-CA)", "-AppleLocale", "en_CA"]
        app.launch()

        // The newest sample is added last, once the rest have been read.
        let newest = row("Fish Chowder Recipe", in: app)
        XCTAssertTrue(newest.waitForExistence(timeout: 120), "the sample library never filled")
        capture("library")

        row("Letter from the Library", in: app).tap()
        XCTAssertTrue(app.buttons["Share PDF"].waitForExistence(timeout: 10))
        // The size estimate arrives after the page thumbnails.
        sleep(3)
        capture("share")

        app.buttons["Edit"].tap()
        XCTAssertTrue(app.buttons["Rotate Right"].firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        capture("edit")
        app.buttons["Done"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(newest.waitForExistence(timeout: 5))
        newest.tap()
        app.buttons["Page 1"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Page 1"].waitForExistence(timeout: 10))
        sleep(1)
        // Select a word in the recipe's second step, then drag the handles to
        // take in a line or two. The positions are for the 6.9-inch iPhone.
        point(0.5, 0.5, in: app).press(forDuration: 1.2)
        sleep(1)
        point(0.496, 0.506, in: app).press(forDuration: 0.3, thenDragTo: point(0.44, 0.536, in: app))
        sleep(1)
        point(0.461, 0.485, in: app).press(forDuration: 0.3, thenDragTo: point(0.11, 0.465, in: app))
        sleep(2)
        capture("select")
        app.buttons["Done"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) {
            app.buttons["Search"].firstMatch.tap()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("furnace")
        XCTAssertTrue(row("Hardware Store Receipt", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(newest.exists, "the search should leave out scans without the word")
        sleep(1)
        capture("search")
    }

    private func row(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func point(_ x: CGFloat, _ y: CGFloat, in app: XCUIApplication) -> XCUICoordinate {
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
