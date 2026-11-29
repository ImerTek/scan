//
//  ScanLibrary.swift
//  Scan
//

import Foundation
import ScanCore
import SwiftData

/// Adds, renames and deletes scans, keeping the SwiftData records and the
/// page images on disk in step.
struct ScanLibrary {
    let context: ModelContext
    let store: ImageStorageService

    /// Saves `pages` as a new scan titled for `date`.
    ///
    /// If anything fails part way, the page images already written are removed,
    /// so a failed scan leaves nothing behind.
    @discardableResult
    func add(_ pages: [ScannedPage], scannedAt date: Date) async throws -> Scan {
        var stored: [ScanPage] = []
        do {
            for page in pages {
                let id = try await store.saveImage(page.image)
                stored.append(ScanPage(imageID: id, lines: page.lines))
            }
            let scan = Scan(title: ScanNaming.defaultTitle(for: date), createdAt: date, pages: stored)
            context.insert(scan)
            try context.save()
            return scan
        } catch {
            context.rollback()
            for page in stored {
                store.deleteImage(uuid: page.imageID)
            }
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
            pages: scan.pages.map { ScanPDF.Page(imageURL: store.imageURL(uuid: $0.imageID), lines: $0.lines) }
        )
    }
}
