//
//  ScanPDF.swift
//  Scan
//

import CoreTransferable
import Foundation
import ScanCore
import UIKit
import UniformTypeIdentifiers

/// A scan's searchable PDF, made from its stored pages when it is shared.
///
/// Nothing is written until the share sheet asks for the file, and it's drawn
/// fresh each time, so the PDF always matches the scan as it is now: its
/// pages' edits, and its colour and quality settings. The file is named after
/// the scan's title.
nonisolated struct ScanPDF: Transferable, Sendable {

    struct Page: Sendable {
        let imageURL: URL
        let lines: [RecognizedLine]
        var turn: QuarterTurn = .none
        var crop: NormalizedBox?
    }

    enum ExportError: LocalizedError {
        case missingPage

        var errorDescription: String? {
            "A page of this scan is missing from the iPhone"
        }
    }

    let title: String
    let pages: [Page]
    var color: PageColor = .color
    var quality: PDFQuality = .standard

    /// Where shared PDFs wait for the share sheet, each in a folder of its own.
    static let exportsFolder = FileManager.default.temporaryDirectory
        .appending(path: "Shared PDFs", directoryHint: .isDirectory)

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { pdf in
            SentTransferredFile(try await pdf.export())
        }
    }

    /// Draws the PDF and writes it to a new folder in `exportsFolder`.
    ///
    /// Drawing a long scan takes a moment, so it runs off the main actor.
    ///
    /// - Returns: The PDF's URL, named from the title by `ScanNaming.pdfFileName`
    @concurrent
    func export() async throws -> URL {
        let data = try pdfData(for: pages)

        let folder = Self.exportsFolder.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: ScanNaming.pdfFileName(for: title))
        try data.write(to: url, options: .atomic)
        return url
    }

    /// About how many bytes the PDF will be, from a PDF of a few of its pages.
    @concurrent
    func estimatedSize() async throws -> Int {
        let samples = SizeEstimate.sampleIndices(pageCount: pages.count)
        let data = try pdfData(for: samples.map { pages[$0] })
        return SizeEstimate.bytes(sampleBytes: data.count, sampleCount: samples.count, pageCount: pages.count)
    }

    /// One page of the PDF, drawn exactly as it's shared, for showing in the app.
    ///
    /// - Parameter index: The page's position in the scan
    @concurrent
    func pageData(at index: Int) async throws -> Data {
        guard pages.indices.contains(index) else { throw ExportError.missingPage }
        return try pdfData(for: [pages[index]])
    }

    /// Draws `pages` at this PDF's settings.
    ///
    /// Each original is let go once its page is drawn, so a long scan holds
    /// only the compressed pages at once.
    private func pdfData(for pages: [Page]) throws -> Data {
        var drawn: [ScannedPage] = []
        for page in pages {
            let next: ScannedPage? = autoreleasepool {
                UIImage(contentsOfFile: page.imageURL.path).flatMap {
                    PageRenderer.pdfPage($0, lines: page.lines, crop: page.crop, turn: page.turn, color: color, quality: quality)
                }
            }
            guard let next else { throw ExportError.missingPage }
            drawn.append(next)
        }
        return SearchablePDFWriter.pdfData(for: drawn)
    }

    /// Removes PDFs left from earlier shares. Called at launch, when no share
    /// sheet can still be reading one.
    static func removeLeftoverExports() {
        try? FileManager.default.removeItem(at: exportsFolder)
    }
}
