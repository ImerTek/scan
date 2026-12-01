//
//  ScanLibrary.swift
//  Scan
//

import Foundation
import ScanCore
import SwiftData

/// Adds, renames, edits and deletes scans, keeping the SwiftData records and
/// the page images on disk in step.
struct ScanLibrary {
    let context: ModelContext
    let store: ImageStorageService

    /// Saves `pages` as a new scan titled for `date`.
    ///
    /// If anything fails part way, the page images already written are removed,
    /// so a failed scan leaves nothing behind.
    @discardableResult
    func add(_ pages: [ScannedPage], scannedAt date: Date) async throws -> Scan {
        try await storing(pages) { stored in
            let scan = Scan(title: ScanNaming.defaultTitle(for: date), createdAt: date, pages: stored)
            context.insert(scan)
            try context.save()
            return scan
        }
    }

    /// Adds `pages` to the end of `scan`. If anything fails, the scan is left
    /// as it was and the new images are removed.
    func append(_ pages: [ScannedPage], to scan: Scan) async throws {
        try await storing(pages) { stored in
            scan.pages += stored
            scan.recognizedText = Scan.searchableText(for: scan.pages)
            try context.save()
        }
    }

    /// Saves the images of `pages`, then runs `commit` with the stored pages.
    /// Undoes both if either fails.
    private func storing<Result>(_ pages: [ScannedPage], commit: ([ScanPage]) throws -> Result) async throws -> Result {
        var stored: [ScanPage] = []
        do {
            for page in pages {
                let id = try await store.saveImage(page.image)
                stored.append(ScanPage(imageID: id, lines: page.lines))
            }
            return try commit(stored)
        } catch {
            context.rollback()
            for page in stored {
                store.deleteImage(uuid: page.imageID)
            }
            throw error
        }
    }

    // MARK: - Pages

    /// Moves pages, as `List`'s `onMove` reports a drag.
    func movePages(of scan: Scan, from source: IndexSet, to destination: Int) throws {
        try change(scan) { scan in
            // `destination` counts the moved pages that sit before it, as List reports it.
            let moved = source.map { scan.pages[$0] }
            let insertion = destination - source.count(in: 0..<destination)
            var pages = scan.pages
            for index in source.reversed() {
                pages.remove(at: index)
            }
            pages.insert(contentsOf: moved, at: insertion)
            scan.pages = pages
        }
    }

    /// Removes a page and its image. The last page can't be removed: delete
    /// the scan instead.
    func deletePage(at index: Int, of scan: Scan) throws {
        guard scan.pages.count > 1, scan.pages.indices.contains(index) else { return }
        let id = scan.pages[index].imageID
        try change(scan) { $0.pages.remove(at: index) }
        store.deleteImage(uuid: id)
    }

    /// Turns a page a quarter turn.
    func turnPage(at index: Int, of scan: Scan, clockwise: Bool) throws {
        guard scan.pages.indices.contains(index) else { return }
        try change(scan) {
            let turn = $0.pages[index].turn
            $0.pages[index].turn = clockwise ? turn.turnedClockwise : turn.turnedCounterClockwise
        }
    }

    /// Crops a page to `crop`, measured on the upright image; nil shows it all again.
    func cropPage(at index: Int, of scan: Scan, to crop: NormalizedBox?) throws {
        guard scan.pages.indices.contains(index) else { return }
        try change(scan) { $0.pages[index].crop = crop }
    }

    // MARK: - Output

    /// Sets how the scan's PDF is coloured and compressed.
    func setOutput(of scan: Scan, color: PageColor, quality: PDFQuality) throws {
        guard scan.color != color || scan.quality != quality else { return }
        try change(scan) {
            $0.color = color
            $0.quality = quality
        }
    }

    /// Makes `edit` and saves it, with the search text brought up to date,
    /// since a crop or a deleted page changes what can be found. A failed save
    /// is undone, so the screen never shows an edit that wasn't kept.
    private func change(_ scan: Scan, _ edit: (Scan) -> Void) throws {
        edit(scan)
        scan.recognizedText = Scan.searchableText(for: scan.pages)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Renames `scan`, tidying the whitespace. A blank title is refused and
    /// the old one kept.
    func rename(_ scan: Scan, to title: String) throws {
        guard let cleaned = ScanNaming.cleanedTitle(title), cleaned != scan.title else { return }
        scan.title = cleaned
        try context.save()
    }

    /// Deletes `scan` and its page images.
    ///
    /// The record goes first: if the save fails the images are still there for
    /// the scan that remains.
    func delete(_ scan: Scan) throws {
        let ids = scan.pages.map(\.imageID)
        context.delete(scan)
        try context.save()
        for id in ids {
            store.deleteImage(uuid: id)
        }
    }

    /// The PDF to share for `scan`, drawn from its stored pages when it's asked for.
    func pdf(for scan: Scan) -> ScanPDF {
        ScanPDF(
            title: scan.title,
            pages: scan.pages.map {
                ScanPDF.Page(imageURL: store.imageURL(uuid: $0.imageID), lines: $0.lines, turn: $0.turn, crop: $0.crop)
            },
            color: scan.color,
            quality: scan.quality
        )
    }
}
