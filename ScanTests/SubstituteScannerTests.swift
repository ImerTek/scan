//
//  SubstituteScannerTests.swift
//  ScanTests
//
//  Carried over from GFPriceChecker (MIT), adapted to Scan's samples and
//  multi-page scans.
//

import Foundation
import ScanCore
import Testing
import UIKit
@testable import Scan

/// Covers the no-camera seam that lets the scan flow run in the Simulator.
///
/// The seam's value rests on one thing the compiler cannot check: that the
/// substitute images are actually *readable*. A sample OCR cannot read gives a
/// PDF with an empty text layer, and that fails silently.
@MainActor
@Suite("Substitute scanner", .serialized)
struct SubstituteScannerTests {

    // MARK: - Source Selection

    @Test("The Simulator always gets the substitute, whatever isSupported says")
    func simulatorGetsTheSubstitute() {
        #expect(DocumentScannerView.source(cameraIsSupported: true, isSimulator: true, hasQueuedImages: false) == .substitute)
        #expect(DocumentScannerView.source(cameraIsSupported: false, isSimulator: true, hasQueuedImages: false) == .substitute)
    }

    @Test("A device with a camera gets the document camera")
    func deviceGetsTheCamera() {
        #expect(DocumentScannerView.source(cameraIsSupported: true, isSimulator: false, hasQueuedImages: false) == .documentCamera)
        #expect(DocumentScannerView.source(cameraIsSupported: false, isSimulator: false, hasQueuedImages: false) == .substitute)
    }

    @Test("A queued scan wins, even on a device")
    func queuedScanWins() {
        #expect(DocumentScannerView.source(cameraIsSupported: true, isSimulator: false, hasQueuedImages: true) == .substitute)
    }

    // MARK: - Samples

    @Test("Every sample in the catalog renders its pages")
    func catalogRenders() {
        let samples = SampleScanImages.catalog
        #expect(samples.count == 3)

        for sample in samples {
            let pages = sample.pages()
            #expect(!pages.isEmpty, "\(sample.id) rendered no pages")
            for page in pages {
                #expect(page.size.width > 0 && page.size.height > 0, "\(sample.id) rendered an empty page")
            }
        }

        let ids = Set(samples.map(\.id))
        #expect(ids.count == samples.count, "sample ids must be unique — they key the ForEach")
        #expect(samples.first { $0.id == "letter-two-pages" }?.pages().count == 2)
    }

    @Test("OCR reads the letter's words")
    func letterIsReadable() async throws {
        let page = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)
        let text = try await OCRService.extractText(from: page).map(\.text).joined(separator: "\n")

        #expect(text.contains("Fernhollow"), "letterhead missing from OCR:\n\(text)")
        #expect(text.contains("renewal"), "body missing from OCR:\n\(text)")
        #expect(text.contains("Thursday"), "body missing from OCR:\n\(text)")
    }

    @Test("OCR reads the receipt's items and total")
    func receiptIsReadable() async throws {
        let page = SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)
        let text = try await OCRService.extractText(from: page).map(\.text).joined(separator: "\n")

        #expect(text.contains("CORNER PANTRY"), "store missing from OCR:\n\(text)")
        #expect(text.contains("CHEDDAR"), "item missing from OCR:\n\(text)")
        #expect(text.contains("21.64"), "total missing from OCR:\n\(text)")
    }

    @Test("OCR boxes follow the image's orientation flag")
    func boxesFollowOrientation() async throws {
        let upright = SampleScanImages.letterPage(SampleScanImages.libraryLetter, page: 0)
        let cgImage = try #require(upright.cgImage)
        // The same pixels, flagged as needing a half turn to display: the
        // letterhead now shows at the bottom of the image as drawn.
        let flipped = UIImage(cgImage: cgImage, scale: upright.scale, orientation: .down)

        let uprightLines = try await OCRService.extractText(from: upright)
        let flippedLines = try await OCRService.extractText(from: flipped)

        let uprightHead = try #require(uprightLines.first { $0.text.contains("Fernhollow Public") })
        let flippedHead = try #require(flippedLines.first { $0.text.contains("Fernhollow Public") },
                                       "the flipped page should still read the right way up")
        #expect(uprightHead.box.y > 0.8, "letterhead should be near the top: \(uprightHead.box)")
        #expect(flippedHead.box.y < 0.2, "letterhead should be near the bottom: \(flippedHead.box)")
    }

    // MARK: - Programmatic Supply

    @Test("The provider hands back queued scans in order, once each")
    func providerIsAFifoQueue() {
        ScannerImageProvider.reset()
        defer { ScannerImageProvider.reset() }

        #expect(ScannerImageProvider.hasPendingScans == false)
        #expect(ScannerImageProvider.takeNext() == nil)

        let letter = SampleScanImages.letterPages(SampleScanImages.libraryLetter)
        let receipt = SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt)
        ScannerImageProvider.enqueue(letter[0], letter[1])
        ScannerImageProvider.enqueue(receipt)

        #expect(ScannerImageProvider.hasPendingScans)
        let first = ScannerImageProvider.takeNext() ?? []
        #expect(first.count == 2)
        #expect(first.first === letter[0] && first.last === letter[1])
        let second = ScannerImageProvider.takeNext() ?? []
        #expect(second.count == 1 && second.first === receipt)
        #expect(ScannerImageProvider.hasPendingScans == false)
        #expect(ScannerImageProvider.takeNext() == nil)
    }

    @Test("Reset drops anything still queued")
    func resetClearsTheQueue() {
        ScannerImageProvider.reset()
        defer { ScannerImageProvider.reset() }

        ScannerImageProvider.enqueue(SampleScanImages.receipt(SampleScanImages.cornerPantryReceipt))
        #expect(ScannerImageProvider.hasPendingScans)

        ScannerImageProvider.reset()
        #expect(ScannerImageProvider.hasPendingScans == false)
    }
}
