//
//  PageEditingTests.swift
//  ScanTests
//

import Foundation
import PDFKit
import ScanCore
import SwiftData
import Testing
import UIKit
@testable import Scan

/// Editing a scan's pages and settings, checked in the records, the files and
/// the PDF that comes out.
@MainActor
@Suite("Page editing", .serialized)
struct PageEditingTests {

    private static let scannedAt = Date(timeIntervalSince1970: 1_795_000_000)

    /// A Letter-shaped page with `top` near its top and `bottom` near its bottom.
    private func page(_ top: String, bottom: String = "footer") -> ScannedPage {
        ScannedPage(image: SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0), lines: [
            RecognizedLine(text: top, box: NormalizedBox(x: 0.1, y: 0.85, width: 0.6, height: 0.04)),
            RecognizedLine(text: bottom, box: NormalizedBox(x: 0.1, y: 0.1, width: 0.6, height: 0.04)),
        ])
    }

    private func export(_ scan: Scan, in test: TestLibrary) async throws -> PDFDocument {
        let url = try await test.library.pdf(for: scan).export()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        return try #require(PDFDocument(url: url))
    }

    @Test("Reordering pages reorders the PDF")
    func reorderPages() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha"), page("bravo"), page("charlie")], scannedAt: Self.scannedAt)

        // Drag the last page to the top.
        try test.library.movePages(of: scan, from: [2], to: 0)
        #expect(scan.pages.map { $0.lines[0].text } == ["charlie", "alpha", "bravo"])

        // Drag the first page below the second, as List reports it.
        try test.library.movePages(of: scan, from: [0], to: 2)
        #expect(scan.pages.map { $0.lines[0].text } == ["alpha", "charlie", "bravo"])

        let pdf = try await export(scan, in: test)
        #expect(pdf.page(at: 1)?.string?.contains("charlie") == true)
    }

    @Test("One page is drawn as the PDF draws it, text and edits included")
    func onePageAsShared() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha"), page("bravo")], scannedAt: Self.scannedAt)
        try test.library.turnPage(at: 1, of: scan, clockwise: true)

        let data = try await test.library.pdf(for: scan).pageData(at: 1)
        let pdf = try #require(PDFDocument(data: data))
        #expect(pdf.pageCount == 1)
        let text = pdf.string ?? ""
        #expect(text.contains("bravo") && !text.contains("alpha"))
        let bounds = try #require(pdf.page(at: 0)).bounds(for: .mediaBox)
        #expect(bounds.width > bounds.height, "the page is shown turned, as it's shared")

        await #expect(throws: ScanPDF.ExportError.self) {
            try await test.library.pdf(for: scan).pageData(at: 2)
        }
    }

    @Test("Deleting a page removes it, its files and its text, but never the last page")
    func deletePage() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha"), page("bravo")], scannedAt: Self.scannedAt)
        let doomed = scan.pages[0].imageID

        try test.library.deletePage(at: 0, of: scan)

        #expect(scan.pages.map { $0.lines[0].text } == ["bravo"])
        #expect(!scan.recognizedText.contains("alpha"))
        #expect(!test.storedFiles().contains { $0.hasPrefix(doomed) }, "the deleted page's files were left behind")
        #expect(test.storedFiles().count == 2)

        try test.library.deletePage(at: 0, of: scan)
        #expect(scan.pages.count == 1, "the last page should stay")
    }

    @Test("Turning a page turns the PDF page and its text layer with it")
    func turnPage() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha")], scannedAt: Self.scannedAt)

        try test.library.turnPage(at: 0, of: scan, clockwise: true)
        #expect(scan.pages[0].turn == .clockwise)

        let pdf = try await export(scan, in: test)
        let pdfPage = try #require(pdf.page(at: 0))
        let bounds = pdfPage.bounds(for: .mediaBox)
        #expect(abs(bounds.width - 792) < 0.5 && abs(bounds.height - 612) < 0.5, "a turned Letter page is landscape: \(bounds)")

        // The line near the top of the upright page now runs down its right-hand side.
        let selection = try #require(pdf.findString("alpha", withOptions: []).first)
        let highlighted = selection.bounds(for: pdfPage)
        #expect(highlighted.midX > bounds.width * 0.75, "highlight \(highlighted) should be on the right")
        #expect(highlighted.height > highlighted.width, "the turned line should run down the page: \(highlighted)")

        try test.library.turnPage(at: 0, of: scan, clockwise: false)
        #expect(scan.pages[0].turn == QuarterTurn.none)
    }

    @Test("Cropping drops the lines cut away from the PDF and from search")
    func cropPage() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha", bottom: "zulu")], scannedAt: Self.scannedAt)

        // The top half of the page.
        try test.library.cropPage(at: 0, of: scan, to: NormalizedBox(x: 0, y: 0.5, width: 1, height: 0.5))

        #expect(scan.recognizedText == "alpha")
        #expect(try test.scans(matching: "zulu").isEmpty)
        let pdf = try await export(scan, in: test)
        let text = pdf.string ?? ""
        #expect(text.contains("alpha") && !text.contains("zulu"), "PDF text: \(text)")
        let bounds = try #require(pdf.page(at: 0)).bounds(for: .mediaBox)
        #expect(abs(bounds.width - 792) < 0.5, "half a Letter page is wider than tall: \(bounds)")

        try test.library.cropPage(at: 0, of: scan, to: nil)
        #expect(scan.recognizedText.contains("zulu"), "uncropping brings the text back")
    }

    @Test("Added pages go on the end, with their text")
    func appendPages() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha")], scannedAt: Self.scannedAt)

        try await test.library.append([page("bravo"), page("charlie")], to: scan)

        #expect(scan.pages.map { $0.lines[0].text } == ["alpha", "bravo", "charlie"])
        #expect(try test.scans(matching: "charlie").count == 1)
        #expect(test.storedFiles().count == 6)
    }

    @Test("The session reads new pages before adding them")
    func sessionAddsPages() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha")], scannedAt: Self.scannedAt)
        let session = ScanSession()

        let added = await session.addPages([SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)], to: scan, in: test.library)

        #expect(added, "pages not added: \(session.state)")
        #expect(scan.pages.count == 2)
        #expect(scan.recognizedText.contains("CHEDDAR"))
    }

    @Test("Smaller settings make a smaller PDF, and the estimate is close")
    func settingsChangeTheSize() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("alpha"), page("bravo")], scannedAt: Self.scannedAt)

        func size(_ color: PageColor, _ quality: PDFQuality) async throws -> Int {
            try test.library.setOutput(of: scan, color: color, quality: quality)
            let url = try await test.library.pdf(for: scan).export()
            defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            return try Data(contentsOf: url).count
        }

        let best = try await size(.color, .best)
        let small = try await size(.color, .small)
        let grey = try await size(.greyscale, .small)
        #expect(small < best, "small \(small) vs best \(best)")
        #expect(grey < small, "greyscale \(grey) vs colour \(small)")
        #expect(scan.color == .greyscale && scan.quality == .small)

        let estimate = try await test.library.pdf(for: scan).estimatedSize()
        #expect(abs(estimate - grey) < grey / 4, "estimate \(estimate) vs actual \(grey)")

        let text = try await export(scan, in: test).string ?? ""
        #expect(text.contains("alpha"), "the text layer survives a small, grey PDF")
    }
}
