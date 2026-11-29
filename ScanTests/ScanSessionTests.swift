//
//  ScanSessionTests.swift
//  ScanTests
//

import Foundation
import PDFKit
import Testing
import UIKit
@testable import Scan

@MainActor
@Suite("Scan session", .serialized)
struct ScanSessionTests {

    private static let scannedAt = Date(timeIntervalSince1970: 1_795_000_000)

    @Test("A scan ends ready to share, as a searchable PDF named after its title")
    func scanBecomesASharablePDF() async throws {
        let session = ScanSession()
        let pages = SampleScanImages.letterPages(SampleScanImages.libraryLetter)

        await session.process(pages, scannedAt: Self.scannedAt)

        guard case .ready(let result) = session.state else {
            Issue.record("expected a ready scan, got \(session.state)")
            return
        }
        #expect(result.pages.count == 2)
        #expect(result.title.hasPrefix("Scan "))
        #expect(result.pdfURL.lastPathComponent == "\(result.title).pdf")

        let pdf = try #require(PDFDocument(url: result.pdfURL), "no PDF at \(result.pdfURL.path)")
        #expect(pdf.pageCount == 2)
        #expect(pdf.string?.contains("lantern") == true)

        session.discard()
    }

    @Test("A new scan replaces the old one and removes its PDF")
    func newScanReplacesTheOld() async throws {
        let session = ScanSession()
        await session.process([SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)],
                              scannedAt: Self.scannedAt)
        guard case .ready(let first) = session.state else {
            Issue.record("expected a ready scan, got \(session.state)")
            return
        }

        await session.process([SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)],
                              scannedAt: Self.scannedAt)
        guard case .ready(let second) = session.state else {
            Issue.record("expected a ready scan, got \(session.state)")
            return
        }

        #expect(!FileManager.default.fileExists(atPath: first.pdfURL.path), "the replaced scan's PDF is left behind")
        #expect(FileManager.default.fileExists(atPath: second.pdfURL.path))

        session.discard()
        #expect(!FileManager.default.fileExists(atPath: second.pdfURL.path), "discard leaves the PDF behind")
        guard case .empty = session.state else {
            Issue.record("expected an empty session after discard, got \(session.state)")
            return
        }
    }

    @Test("An unreadable page reports an error instead of a PDF")
    func unreadablePageFails() async {
        let session = ScanSession()
        // A UIImage with no bitmap behind it, which Vision cannot read.
        await session.process([UIImage()], scannedAt: Self.scannedAt)

        guard case .failed(let message) = session.state else {
            Issue.record("expected a failure, got \(session.state)")
            return
        }
        #expect(message.contains("invalid"), "unexpected message: \(message)")
    }
}
