import Testing
@testable import ScanCore

@Suite struct GeometryTests {

    private func approx(_ a: PageRect, _ b: PageRect, tolerance: Double = 1e-9) -> Bool {
        abs(a.x - b.x) < tolerance && abs(a.y - b.y) < tolerance
            && abs(a.width - b.width) < tolerance && abs(a.height - b.height) < tolerance
    }

    @Test func boxNearTheTopOfTheImageLandsNearTheTopOfThePage() {
        // Vision: a line whose bottom edge is 80% of the way up, 10% tall, so it touches the top.
        let box = NormalizedBox(x: 0.1, y: 0.9, width: 0.5, height: 0.1)
        let rect = PageGeometry.pageRect(for: box, on: PageSize(width: 600, height: 800))
        #expect(approx(rect, PageRect(x: 60, y: 0, width: 300, height: 80)))
    }

    @Test func boxAtTheBottomOfTheImageLandsAtTheBottomOfThePage() {
        let box = NormalizedBox(x: 0, y: 0, width: 1, height: 0.25)
        let rect = PageGeometry.pageRect(for: box, on: PageSize(width: 600, height: 800))
        #expect(approx(rect, PageRect(x: 0, y: 600, width: 600, height: 200)))
    }

    @Test func quarterTurnClockwiseMovesTheTopLeftCornerToTheTopRight() {
        // A box in the top-left corner of a portrait image.
        let box = NormalizedBox(x: 0, y: 0.8, width: 0.3, height: 0.2)
        let turned = PageGeometry.rotate(box, by: .clockwise)
        // After a clockwise turn it hugs the top-right, with width and height swapped.
        #expect(abs(turned.x - 0.8) < 1e-9 && abs(turned.y - 0.7) < 1e-9)
        #expect(abs(turned.width - 0.2) < 1e-9 && abs(turned.height - 0.3) < 1e-9)
    }

    @Test(arguments: QuarterTurn.allCases)
    func fourTurnsOfAnyStartingTurnComeBackToTheSameBox(start: QuarterTurn) {
        let box = NormalizedBox(x: 0.12, y: 0.34, width: 0.4, height: 0.05)
        var b = PageGeometry.rotate(box, by: start)
        var turn = QuarterTurn.none
        for _ in 0..<4 {
            b = PageGeometry.rotate(b, by: .clockwise)
            turn = turn.turnedClockwise
        }
        #expect(turn == .none)
        #expect(abs(b.x - PageGeometry.rotate(box, by: start).x) < 1e-9)
        #expect(abs(b.y - PageGeometry.rotate(box, by: start).y) < 1e-9)
    }

    @Test func counterClockwiseUndoesClockwise() {
        let box = NormalizedBox(x: 0.12, y: 0.34, width: 0.4, height: 0.05)
        let back = PageGeometry.rotate(PageGeometry.rotate(box, by: .clockwise), by: .counterClockwise)
        #expect(abs(back.x - box.x) < 1e-9 && abs(back.y - box.y) < 1e-9)
        #expect(abs(back.width - box.width) < 1e-9 && abs(back.height - box.height) < 1e-9)
    }

    @Test func halfTurnIsTwoQuarterTurns() {
        let box = NormalizedBox(x: 0.12, y: 0.34, width: 0.4, height: 0.05)
        let twice = PageGeometry.rotate(PageGeometry.rotate(box, by: .clockwise), by: .clockwise)
        let half = PageGeometry.rotate(box, by: .half)
        #expect(abs(twice.x - half.x) < 1e-9 && abs(twice.y - half.y) < 1e-9)
    }

    @Test func turningSwapsPageSidesOnlyForQuarterTurns() {
        let size = PageSize(width: 612, height: 792)
        #expect(PageGeometry.rotate(size, by: .clockwise) == PageSize(width: 792, height: 612))
        #expect(PageGeometry.rotate(size, by: .half) == size)
    }

    @Test func pageKeepsTheImageProportionsAndFitsLetter() {
        // A receipt: long and thin.
        let page = PageGeometry.pageSize(forImage: PageSize(width: 1000, height: 4000))
        #expect(page.height == 792)
        #expect(page.width == 198)
        // A landscape photo of a page.
        let wide = PageGeometry.pageSize(forImage: PageSize(width: 4000, height: 3000))
        #expect(wide.width == 792)
        #expect(wide.height == 594)
    }

    @Test func emptyImageFallsBackToPaper() {
        #expect(PageGeometry.pageSize(forImage: PageSize(width: 0, height: 10)) == .letter)
    }

    @Test func horizontalScaleStretchesNarrowTextAndIgnoresZeroWidths() {
        #expect(PageGeometry.horizontalScale(measuredWidth: 50, targetWidth: 100) == 2)
        #expect(PageGeometry.horizontalScale(measuredWidth: 0, targetWidth: 100) == 1)
    }

    @Test func fontSizeMakesTheFontAsTallAsTheLine() {
        // A font 1.25 points tall per point of size fills a 25-point line at size 20.
        #expect(PageGeometry.fontSize(forLineHeight: 25, heightPerPoint: 1.25) == 20)
    }

    @Test func fontSizeIsZeroWhenThereIsNothingToSize() {
        #expect(PageGeometry.fontSize(forLineHeight: 0, heightPerPoint: 1.2) == 0)
        #expect(PageGeometry.fontSize(forLineHeight: 12, heightPerPoint: 0) == 0)
    }
}
