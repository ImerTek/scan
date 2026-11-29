//
//  ScanLibraryTests.swift
//  ScanTests
//

import Foundation
import PDFKit
import ScanCore
import SwiftData
import Testing
import UIKit
@testable import Scan

/// The library's records and files, with pages whose text is given rather
/// than recognised, so the tests run fast and know exactly what each page says.
@MainActor
@Suite("Scan library", .serialized)
struct ScanLibraryTests {

    private static let scannedAt = Date(timeIntervalSince1970: 1_795_000_000)

    /// A page with one line of `text` across its upper half.
    private func page(_ text: String) -> ScannedPage {
        ScannedPage(image: SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt), lines: [RecognizedLine(text: text, box: NormalizedBox(x: 0.1, y: 0.6, width: 0.8, height: 0.05))])
    }

    @Test("Search matches titles and page text, ignoring case")
    func searchMatchesTitleAndText() async throws {
        let test = try TestLibrary()
        let hydro = try await test.library.add([page("Newfoundland Power account 4411")], scannedAt: Self.scannedAt)
        try test.library.rename(hydro, to: "Hydro bill")
        let letter = try await test.library.add([page("Dear member, your renewal is due")],
                                                scannedAt: Self.scannedAt.addingTimeInterval(60))

        #expect(try test.scans().map(\.title) == [letter.title, "Hydro bill"], "newest first, blank query matches all")
        #expect(try test.scans(matching: "hydro").map(\.title) == ["Hydro bill"], "by title")
        #expect(try test.scans(matching: "RENEWAL").map(\.title) == [letter.title], "by text")
        #expect(try test.scans(matching: "  4411 ").map(\.title) == ["Hydro bill"], "query is trimmed")
        #expect(try test.scans(matching: "zebra").isEmpty)
    }

    @Test("Rename tidies the title and refuses a blank one")
    func renameTidiesTitle() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("text")], scannedAt: Self.scannedAt)

        try test.library.rename(scan, to: "  Tax\n letter ")
        #expect(scan.title == "Tax letter")

        try test.library.rename(scan, to: "   ")
        #expect(scan.title == "Tax letter")
    }

    @Test("Deleting a scan removes its record and its page images")
    func deleteRemovesFiles() async throws {
        let test = try TestLibrary()
        let kept = try await test.library.add([page("kept")], scannedAt: Self.scannedAt)
        let doomed = try await test.library.add([page("one"), page("two")], scannedAt: Self.scannedAt)
        #expect(test.storedFiles().count == 6)

        try test.library.delete(doomed)

        #expect(try test.scans().map(\.persistentModelID) == [kept.persistentModelID])
        let keptID = try #require(kept.pages.first?.imageID)
        #expect(Set(test.storedFiles()) == ["\(keptID).jpg", "\(keptID)_thumb.jpg"])
    }

    @Test("The shared PDF is drawn from the stored pages, under the current title")
    func pdfIsDrawnFromStoredPages() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("Fernhollow"), page("lantern")], scannedAt: Self.scannedAt)
        try test.library.rename(scan, to: "Library: renewal")

        let url = try await test.library.pdf(for: scan).export()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        #expect(url.lastPathComponent == "Library- renewal.pdf")
        let pdf = try #require(PDFDocument(url: url))
        #expect(pdf.pageCount == 2)
        #expect(pdf.page(at: 0)?.string?.contains("Fernhollow") == true)
        #expect(pdf.page(at: 1)?.string?.contains("lantern") == true)
    }

    @Test("A page missing from disk stops the PDF instead of leaving a gap")
    func missingPageFailsExport() async throws {
        let test = try TestLibrary()
        let scan = try await test.library.add([page("one"), page("two")], scannedAt: Self.scannedAt)
        test.store.deleteImage(uuid: scan.pages[1].imageID)

        await #expect(throws: ScanPDF.ExportError.self) {
            _ = try await test.library.pdf(for: scan).export()
        }
    }

    /// In-memory stores skip encoding; this saves to a real file and opens it
    /// again, the way the app does on the next launch.
    @Test("Pages and their lines survive closing and reopening the store")
    func pagesPersistOnDisk() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ScanStore-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let storeURL = folder.appending(path: "Scans.store")
        let pages = [
            ScanPage(imageID: "A", lines: [RecognizedLine(text: "first", box: NormalizedBox(x: 0.1, y: 0.2, width: 0.3, height: 0.04))]),
            ScanPage(imageID: "B", lines: []),
            ScanPage(imageID: "C", lines: [
                RecognizedLine(text: "third", box: NormalizedBox(x: 0.5, y: 0.6, width: 0.2, height: 0.03)),
                RecognizedLine(text: "fourth", box: NormalizedBox(x: 0.5, y: 0.5, width: 0.2, height: 0.03)),
            ]),
        ]

        do {
            let container = try ModelContainer(for: Scan.self, configurations: ModelConfiguration(url: storeURL))
            container.mainContext.insert(Scan(title: "Saved", createdAt: Self.scannedAt, pages: pages))
            try container.mainContext.save()
        }

        let reopened = try ModelContainer(for: Scan.self, configurations: ModelConfiguration(url: storeURL))
        let scans = try reopened.mainContext.fetch(FetchDescriptor<Scan>())
        #expect(scans.count == 1)
        #expect(scans.first?.pages == pages)
        #expect(scans.first?.recognizedText == "first\nthird\nfourth")
    }
}
