import Testing
@testable import ScanCore

@Suite struct PageEditsTests {

    private func close(_ a: NormalizedBox, _ b: NormalizedBox, tolerance: Double = 1e-9) -> Bool {
        abs(a.x - b.x) < tolerance && abs(a.y - b.y) < tolerance
            && abs(a.width - b.width) < tolerance && abs(a.height - b.height) < tolerance
    }

    @Test func turnsUndoAndStepBothWays() {
        for turn in QuarterTurn.allCases {
            #expect(turn.turnedClockwise.turnedCounterClockwise == turn)
            #expect(QuarterTurn(rawValue: (turn.rawValue + turn.inverse.rawValue) % 4) == QuarterTurn.none)
        }
        #expect(QuarterTurn.none.turnedCounterClockwise == .counterClockwise)
        #expect(QuarterTurn.clockwise.inverse == .counterClockwise)
        #expect(QuarterTurn.half.inverse == .half)
    }

    @Test func aLineInsideTheCropIsMeasuredFromTheCrop() {
        // The top half of the page.
        let crop = NormalizedBox(x: 0, y: 0.5, width: 1, height: 0.5)
        let line = NormalizedBox(x: 0.1, y: 0.8, width: 0.5, height: 0.05)
        let inside = PageEdits.box(line, inCrop: crop)
        #expect(inside.map { close($0, NormalizedBox(x: 0.1, y: 0.6, width: 0.5, height: 0.1)) } == true)
    }

    @Test func aLineWhoseCentreIsCutOffIsDropped() {
        let crop = NormalizedBox(x: 0, y: 0.5, width: 1, height: 0.5)
        #expect(PageEdits.box(NormalizedBox(x: 0.1, y: 0.2, width: 0.5, height: 0.05), inCrop: crop) == nil)
        // Straddling the edge with most of it outside.
        #expect(PageEdits.box(NormalizedBox(x: 0.1, y: 0.45, width: 0.5, height: 0.08), inCrop: crop) == nil)
    }

    @Test func aLineStraddlingTheCropIsTrimmedToIt() {
        let crop = NormalizedBox(x: 0.2, y: 0, width: 0.8, height: 1)
        let inside = PageEdits.box(NormalizedBox(x: 0.1, y: 0.5, width: 0.5, height: 0.1), inCrop: crop)
        #expect(inside.map { close($0, NormalizedBox(x: 0, y: 0.5, width: 0.5, height: 0.1)) } == true)
    }

    @Test func linesAreCroppedThenTurned() {
        let lines = [
            RecognizedLine(text: "kept", box: NormalizedBox(x: 0, y: 0.9, width: 0.5, height: 0.1)),
            RecognizedLine(text: "cut", box: NormalizedBox(x: 0, y: 0.1, width: 0.5, height: 0.1)),
        ]
        let crop = NormalizedBox(x: 0, y: 0.5, width: 1, height: 0.5)
        let edited = PageEdits.lines(lines, crop: crop, turn: .clockwise)

        #expect(edited.map(\.text) == ["kept"])
        // Cropped: the top-left corner of the crop, (0, 0.8, 0.5, 0.2). Turned clockwise it hugs the top-right.
        let expected = PageGeometry.rotate(NormalizedBox(x: 0, y: 0.8, width: 0.5, height: 0.2), by: .clockwise)
        #expect(close(edited[0].box, expected))
        #expect(close(expected, NormalizedBox(x: 0.8, y: 0.5, width: 0.2, height: 0.5)))
    }

    @Test func linesWithNoEditsAreUnchanged() {
        let lines = [RecognizedLine(text: "a", box: NormalizedBox(x: 0.1, y: 0.2, width: 0.3, height: 0.04))]
        #expect(PageEdits.lines(lines, crop: nil, turn: .none) == lines)
    }

    @Test func editedSizeCropsThenSwapsSides() {
        let size = PageEdits.size(ofImage: PageSize(width: 1000, height: 2000),
                                  crop: NormalizedBox(x: 0, y: 0, width: 0.5, height: 0.25), turn: .clockwise)
        #expect(size == PageSize(width: 500, height: 500))
        #expect(PageEdits.size(ofImage: PageSize(width: 1000, height: 2000), crop: nil, turn: .counterClockwise)
                == PageSize(width: 2000, height: 1000))
    }

    @Test func noCropShowsTheWholePage() {
        for turn in QuarterTurn.allCases {
            #expect(close(PageEdits.displayedCrop(nil, turn: turn), .whole))
            #expect(PageEdits.crop(fromDisplayed: .whole, turn: turn) == nil)
        }
    }

    @Test(arguments: QuarterTurn.allCases)
    func aCropDrawnOnTheScreenComesBackTheSame(turn: QuarterTurn) throws {
        let crop = NormalizedBox(x: 0.1, y: 0.2, width: 0.5, height: 0.6)
        let shown = PageEdits.displayedCrop(crop, turn: turn)
        let kept = try #require(PageEdits.crop(fromDisplayed: shown, turn: turn))
        #expect(close(kept, crop))
    }

    @Test func aCropOfTheTopOfAnUprightPageIsTheTopOfTheImage() throws {
        // Drawn on screen across the top quarter, measured from the top-left.
        let kept = try #require(PageEdits.crop(fromDisplayed: NormalizedBox(x: 0, y: 0, width: 1, height: 0.25), turn: .none))
        // Vision's boxes measure from the bottom-left, so that's the band from 0.75 up.
        #expect(close(kept, NormalizedBox(x: 0, y: 0.75, width: 1, height: 0.25)))
    }

    @Test func aCropOfTheTopOfAPageTurnedClockwiseIsTheImagesLeftSide() throws {
        // The top of a page turned clockwise was the image's left edge.
        let kept = try #require(PageEdits.crop(fromDisplayed: NormalizedBox(x: 0, y: 0, width: 1, height: 0.25), turn: .clockwise))
        #expect(close(kept, NormalizedBox(x: 0, y: 0, width: 0.25, height: 1)))
    }

    @Test func aCropIsKeptOnThePageAndNotTooSmall() {
        let clamped = PageEdits.clamp(NormalizedBox(x: 0.98, y: -0.2, width: 0.001, height: 0.5))
        #expect(close(clamped, NormalizedBox(x: 0.95, y: 0, width: 0.05, height: 0.5)))
        #expect(close(PageEdits.clamp(NormalizedBox(x: -1, y: -1, width: 3, height: 3)), .whole))
    }
}

@Suite struct CropHandleTests {

    private func close(_ a: NormalizedBox, _ b: NormalizedBox) -> Bool {
        abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9 && abs(a.width - b.width) < 1e-9 && abs(a.height - b.height) < 1e-9
    }

    @Test func draggingACornerKeepsTheOppositeCornerStill() {
        let rect = NormalizedBox(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        #expect(close(PageEdits.drag(.topLeft, of: rect, dx: 0.1, dy: -0.1), NormalizedBox(x: 0.3, y: 0.1, width: 0.5, height: 0.7)))
        #expect(close(PageEdits.drag(.bottomRight, of: rect, dx: 0.1, dy: 0.1), NormalizedBox(x: 0.2, y: 0.2, width: 0.7, height: 0.7)))
        #expect(close(PageEdits.drag(.topRight, of: rect, dx: -0.1, dy: 0.1), NormalizedBox(x: 0.2, y: 0.3, width: 0.5, height: 0.5)))
        #expect(close(PageEdits.drag(.bottomLeft, of: rect, dx: -0.1, dy: -0.1), NormalizedBox(x: 0.1, y: 0.2, width: 0.7, height: 0.5)))
    }

    @Test func aCornerStopsAtThePageEdge() {
        let rect = NormalizedBox(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        #expect(close(PageEdits.drag(.topLeft, of: rect, dx: -1, dy: -1), NormalizedBox(x: 0, y: 0, width: 0.8, height: 0.8)))
        #expect(close(PageEdits.drag(.bottomRight, of: rect, dx: 1, dy: 1), NormalizedBox(x: 0.2, y: 0.2, width: 0.8, height: 0.8)))
    }

    @Test func aCornerCantCrossTheOppositeOne() {
        let rect = NormalizedBox(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        let squeezed = PageEdits.drag(.topLeft, of: rect, dx: 0.9, dy: 0.9)
        #expect(close(squeezed, NormalizedBox(x: 0.75, y: 0.75, width: 0.05, height: 0.05)))
    }

    @Test func movingStopsAtThePageEdge() {
        let rect = NormalizedBox(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        #expect(close(PageEdits.move(rect, dx: 0.1, dy: -0.1), NormalizedBox(x: 0.3, y: 0.1, width: 0.6, height: 0.6)))
        #expect(close(PageEdits.move(rect, dx: 1, dy: -1), NormalizedBox(x: 0.4, y: 0, width: 0.6, height: 0.6)))
    }
}

@Suite struct OutputSettingsTests {

    @Test func smallerPresetsKeepFewerPixelsAndCompressHarder() {
        let scan = PageSize(width: 2550, height: 3300)
        let small = PDFQuality.small.pixelSize(for: scan)
        let standard = PDFQuality.standard.pixelSize(for: scan)
        let best = PDFQuality.best.pixelSize(for: scan)

        #expect(small.height == 1650 && small.width == 1275)
        #expect(standard.height == 2400)
        #expect(best == scan)
        #expect(PDFQuality.small.jpegQuality < PDFQuality.standard.jpegQuality)
        #expect(PDFQuality.standard.jpegQuality < PDFQuality.best.jpegQuality)
    }

    @Test func aSmallScanIsNeverEnlarged() {
        let receipt = PageSize(width: 900, height: 1500)
        for quality in PDFQuality.allCases {
            #expect(quality.pixelSize(for: receipt) == receipt)
        }
    }

    @Test func samplesSpreadThroughTheScan() {
        #expect(SizeEstimate.sampleIndices(pageCount: 0) == [])
        #expect(SizeEstimate.sampleIndices(pageCount: 2) == [0, 1])
        #expect(SizeEstimate.sampleIndices(pageCount: 3) == [0, 1, 2])
        #expect(SizeEstimate.sampleIndices(pageCount: 11) == [0, 5, 10])
        #expect(SizeEstimate.sampleIndices(pageCount: 10, limit: 1) == [0])
    }

    @Test func theEstimateScalesTheSamplesToEveryPage() {
        #expect(SizeEstimate.bytes(sampleBytes: 300_000, sampleCount: 3, pageCount: 12) == 1_200_000)
        #expect(SizeEstimate.bytes(sampleBytes: 300_000, sampleCount: 0, pageCount: 12) == 0)
    }

    @Test func settingsKeepTheirStoredNames() {
        // These raw values are saved in the library; renaming one would lose the setting.
        #expect(PageColor.allCases.map(\.rawValue) == ["color", "greyscale", "blackAndWhite"])
        #expect(PDFQuality.allCases.map(\.rawValue) == ["small", "standard", "best"])
    }
}
