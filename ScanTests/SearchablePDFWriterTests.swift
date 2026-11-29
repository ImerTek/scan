//
//  SearchablePDFWriterTests.swift
//  ScanTests
//

import Foundation
import PDFKit
import ScanCore
import Testing
import UIKit
@testable import Scan

/// Builds PDFs from the drawn samples with real OCR, then reads them back with
/// PDFKit, the way Files and Preview would.
@MainActor
@Suite("Searchable PDF writer", .serialized)
struct SearchablePDFWriterTests {

    private func scannedPages(_ images: [UIImage], using engine: OCRService.Engine = .lines) async throws -> [ScannedPage] {
        var pages: [ScannedPage] = []
        for image in images {
            pages.append(ScannedPage(image: image, lines: try await OCRService.extractText(from: image, using: engine)))
        }
        return pages
    }

    private func document(for images: [UIImage]) async throws -> PDFDocument {
        let data = SearchablePDFWriter.pdfData(for: try await scannedPages(images))
        return try #require(PDFDocument(data: data), "the writer's output is not a readable PDF")
    }

    @Test("The PDF's text layer holds the words printed on the page")
    func pdfIsSearchable() async throws {
        let letter = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)
        let pdf = try await document(for: [letter])
        let text = pdf.string ?? ""

        #expect(text.contains("Fernhollow"), "letterhead missing from the PDF text:\n\(text)")
        #expect(text.contains("renewal"), "body missing from the PDF text:\n\(text)")
        #expect(text.contains("Thursday"), "body missing from the PDF text:\n\(text)")
        #expect(!pdf.findString("Thursday", withOptions: []).isEmpty, "PDFKit search does not find a printed word")
    }

    @Test("Each scanned page becomes a page of its own, in order")
    func pagesStayInOrder() async throws {
        let pdf = try await document(for: SampleScanImages.letterPages(SampleScanImages.libraryLetter))
        #expect(pdf.pageCount == 2)

        let first = pdf.page(at: 0)?.string ?? ""
        let second = pdf.page(at: 1)?.string ?? ""
        #expect(first.contains("renewal") && !first.contains("lantern"), "page 1 text:\n\(first)")
        #expect(second.contains("lantern") && !second.contains("renewal"), "page 2 text:\n\(second)")
    }

    @Test("A page is the image's shape, its longer side Letter's")
    func pageSizeMatchesTheImage() async throws {
        let letter = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)
        let receipt = SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)
        let pdf = try await document(for: [letter, receipt])

        let letterBounds = try #require(pdf.page(at: 0)).bounds(for: .mediaBox)
        #expect(abs(letterBounds.width - 612) < 0.5 && abs(letterBounds.height - 792) < 0.5,
                "a Letter-shaped scan should give a Letter page: \(letterBounds)")

        // 900 × 1500 fitted to a 792-point long side.
        let receiptBounds = try #require(pdf.page(at: 1)).bounds(for: .mediaBox)
        #expect(abs(receiptBounds.height - 792) < 0.5 && abs(receiptBounds.width - 475.2) < 0.5,
                "the receipt page should keep the receipt's proportions: \(receiptBounds)")
    }

    /// The text check above passes even if the layer is upside down or in the
    /// wrong corner. This one checks that selecting a word highlights the place
    /// it was printed, which is what a reader sees.
    @Test("Selecting a line highlights where it was printed")
    func selectionLinesUpWithThePrint() async throws {
        let image = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)
        let scanned = try await scannedPages([image])
        let pdf = try #require(PDFDocument(data: SearchablePDFWriter.pdfData(for: scanned)))
        let page = try #require(pdf.page(at: 0))

        let line = try #require(scanned[0].lines.first { $0.text.contains("Fernhollow Public Library") })
        let pageSize = PageSize(width: 612, height: 792)
        let printed = PageGeometry.pageRect(for: line.box, on: pageSize)
        // PDFKit measures from the bottom-left.
        let expected = CGRect(x: printed.x, y: pageSize.height - printed.y - printed.height,
                              width: printed.width, height: printed.height)

        let selection = try #require(pdf.findString("Fernhollow Public Library", withOptions: []).first)
        let highlighted = selection.bounds(for: page)

        #expect(abs(highlighted.midX - expected.midX) < 6, "highlight \(highlighted) vs print \(expected)")
        #expect(abs(highlighted.midY - expected.midY) < 6, "highlight \(highlighted) vs print \(expected)")
        #expect(abs(highlighted.width - expected.width) < expected.width * 0.1,
                "highlight \(highlighted) should span the printed line \(expected)")
    }

    /// Both engines feed the same writer. Which gives the better text layer is
    /// judged on real scans; this only checks that either one works, and
    /// prints the two side by side.
    @Test("Either recognition engine gives a searchable PDF", arguments: OCRService.Engine.allCases)
    func eitherEngineWorks(engine: OCRService.Engine) async throws {
        let images = SampleScanImages.letterPages(SampleScanImages.libraryLetter)
        let scanned = try await scannedPages(images, using: engine)
        let pdf = try #require(PDFDocument(data: SearchablePDFWriter.pdfData(for: scanned)))
        let text = pdf.string ?? ""

        print("🔎 \(engine.title): \(scanned.map(\.lines.count)) lines per page")
        for word in ["Fernhollow", "renewal", "Thursday", "lantern", "volunteers"] {
            #expect(text.contains(word), "\(engine.title) lost \"\(word)\":\n\(text)")
        }
    }
}
