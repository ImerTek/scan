//
//  ScanSessionTests.swift
//  ScanTests
//

import Foundation
import ScanCore
import SwiftData
import Testing
import UIKit
@testable import Scan

@MainActor
@Suite("Scan session", .serialized)
struct ScanSessionTests {

    private static let scannedAt = Date(timeIntervalSince1970: 1_795_000_000)

    @Test("A scan is read and saved to the library with its pages and text")
    func scanIsSaved() async throws {
        let test = try TestLibrary()
        let session = ScanSession()
        let pages = SampleScanImages.letterPages(SampleScanImages.libraryLetter)

        let scan = try #require(await session.process(pages, into: test.library, scannedAt: Self.scannedAt),
                                "no scan saved: \(session.state)")

        guard case .idle = session.state else {
            Issue.record("expected the session to be idle, got \(session.state)")
            return
        }
        #expect(try test.scans().map(\.persistentModelID) == [scan.persistentModelID])
        #expect(scan.title.hasPrefix("Scan "))
        #expect(scan.createdAt == Self.scannedAt)
        #expect(scan.pages.count == 2)
        #expect(scan.recognizedText.contains("renewal") && scan.recognizedText.contains("lantern"))
        #expect(scan.pages[0].lines.contains { $0.text.contains("Fernhollow") }, "page 1 lost its lines")
        #expect(test.storedFiles().count == 4, "expected an image and a thumbnail per page: \(test.storedFiles())")
    }

    @Test("An unreadable page reports an error and saves nothing")
    func unreadablePageFails() async throws {
        let test = try TestLibrary()
        let session = ScanSession()
        let good = SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)
        // A UIImage with no bitmap behind it, which Vision cannot read.
        let scan = await session.process([good, UIImage()], into: test.library, scannedAt: Self.scannedAt)

        #expect(scan == nil)
        let message = try #require(session.failureMessage, "expected a failure, got \(session.state)")
        #expect(message.contains("invalid"), "unexpected message: \(message)")
        #expect(try test.scans().isEmpty)
        #expect(test.storedFiles().isEmpty, "files left behind: \(test.storedFiles())")

        session.dismissFailure()
        #expect(session.failureMessage == nil)
    }
}
