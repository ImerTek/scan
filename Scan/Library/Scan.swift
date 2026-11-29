//
//  Scan.swift
//  Scan
//

import Foundation
import ScanCore
import SwiftData

/// A scan kept in the library: its title, when it was made, and its pages.
///
/// The page images live on disk, in `ImageStorageService`, under the UUIDs the
/// pages keep. Each page also keeps the lines recognition found on it, so the
/// searchable PDF can be drawn again whenever the scan is shared, without
/// reading the page a second time.
@Model
final class Scan {
    /// Shown in the library and used as the PDF's file name. Starts as
    /// `ScanNaming.defaultTitle` and can be renamed.
    var title: String

    var createdAt: Date

    /// The pages, in order.
    var pages: [ScanPage]

    /// Every recognised line on every page, one per line, for search.
    var recognizedText: String

    init(title: String, createdAt: Date, pages: [ScanPage]) {
        self.title = title
        self.createdAt = createdAt
        self.pages = pages
        self.recognizedText = Self.searchableText(for: pages)
    }

    /// The text search looks through for `pages`.
    static func searchableText(for pages: [ScanPage]) -> String {
        pages.flatMap(\.lines).map(\.text).joined(separator: "\n")
    }

    /// Scans whose title or text contains `query`, ignoring case and accents.
    /// A blank query matches every scan.
    static func matching(_ query: String) -> Predicate<Scan> {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return #Predicate<Scan> { scan in
            query.isEmpty
                || scan.title.localizedStandardContains(query)
                || scan.recognizedText.localizedStandardContains(query)
        }
    }
}

/// One page of a scan: the stored image's UUID, and the text read from it.
nonisolated struct ScanPage: Codable, Hashable, Sendable {
    var imageID: String
    var lines: [RecognizedLine]
}
