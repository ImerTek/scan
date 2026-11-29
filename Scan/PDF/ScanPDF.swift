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
/// fresh each time, so the PDF always matches the scan as it is now. The file
/// is named after the scan's title.
nonisolated struct ScanPDF: Transferable, Sendable {

    struct Page: Sendable {
        let imageURL: URL
        let lines: [RecognizedLine]
    }

    enum ExportError: LocalizedError {
        case missingPage

        var errorDescription: String? {
            "A page of this scan is missing from the iPhone"
        }
    }

    let title: String
    let pages: [Page]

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
        var scanned: [ScannedPage] = []
        for page in pages {
            guard let image = UIImage(contentsOfFile: page.imageURL.path) else {
                throw ExportError.missingPage
            }
            scanned.append(ScannedPage(image: image, lines: page.lines))
        }
        let data = SearchablePDFWriter.pdfData(for: scanned)

        let folder = Self.exportsFolder.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: ScanNaming.pdfFileName(for: title))
        try data.write(to: url, options: .atomic)
        return url
    }

    /// Removes PDFs left from earlier shares. Called at launch, when no share
    /// sheet can still be reading one.
    static func removeLeftoverExports() {
        try? FileManager.default.removeItem(at: exportsFolder)
    }
}
