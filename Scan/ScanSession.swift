//
//  ScanSession.swift
//  Scan
//

import Foundation
import Observation
import ScanCore
import UIKit

/// The scan on screen: reads the text on each page, writes the searchable PDF,
/// and keeps it ready to share.
///
/// Phase 1 holds a single scan, kept only until the next one replaces it. The
/// PDF waits in a folder of its own in the temporary directory, so the share
/// sheet can hand it out under the scan's title.
@Observable
final class ScanSession {

    struct Result {
        let title: String
        let pages: [UIImage]
        let pdfURL: URL
    }

    enum State {
        case empty
        case reading(page: Int, of: Int)
        case ready(Result)
        case failed(String)
    }

    private(set) var state: State = .empty

    /// How the next scan's text is read. Release builds always use `.lines`;
    /// Debug builds can switch, to compare the two on real scans.
    var engine: OCRService.Engine = .lines

    /// The folder holding the current PDF, removed when the scan is replaced.
    private var folder: URL?

    var isWorking: Bool {
        if case .reading = state { return true }
        return false
    }

    /// Replaces the current scan with `images`, read and written as a searchable PDF.
    func process(_ images: [UIImage], scannedAt date: Date = .now) async {
        guard !images.isEmpty else { return }
        discard()

        do {
            var pages: [ScannedPage] = []
            for (index, image) in images.enumerated() {
                state = .reading(page: index + 1, of: images.count)
                let lines = try await OCRService.extractText(from: image, using: engine)
                pages.append(ScannedPage(image: image, lines: lines))
            }

            let title = ScanNaming.defaultTitle(for: date)
            let data = await Self.render(pages)

            let folder = FileManager.default.temporaryDirectory
                .appending(path: UUID().uuidString, directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.folder = folder

            let url = folder.appending(path: ScanNaming.pdfFileName(for: title))
            try data.write(to: url, options: .atomic)

            state = .ready(Result(title: title, pages: images, pdfURL: url))
        } catch {
            ErrorHandler.shared.log(error, context: "Making the PDF")
            state = .failed(ErrorHandler.shared.userMessage(for: error))
        }
    }

    /// Drops the current scan and its PDF.
    func discard() {
        if let folder {
            try? FileManager.default.removeItem(at: folder)
        }
        folder = nil
        state = .empty
    }

    /// Drawing every page into the PDF takes a moment for a long scan, so it
    /// runs off the main actor.
    @concurrent
    private nonisolated static func render(_ pages: [ScannedPage]) async -> Data {
        SearchablePDFWriter.pdfData(for: pages)
    }
}
