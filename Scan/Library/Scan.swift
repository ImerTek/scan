//
//  Scan.swift
//  Scan
//

import Foundation
import ScanCore
import SwiftData

/// A scan kept in the library: its title, when it was made, its pages, and
/// how its PDF is drawn.
///
/// The page images live on disk, in `ImageStorageService`, under the UUIDs the
/// pages keep. Each page also keeps the lines recognition found on it, so the
/// searchable PDF can be drawn again whenever the scan is shared, without
/// reading the page a second time. Edits and output settings are applied when
/// the page is drawn; the stored image stays the original.
@Model
final class Scan {
    /// Shown in the library and used as the PDF's file name. Starts as
    /// `ScanNaming.defaultTitle` and can be renamed.
    var title: String

    var createdAt: Date

    /// The pages, in order.
    var pages: [ScanPage]

    /// Every line that can be seen on every page, one per line, for search.
    var recognizedText: String

    /// How the PDF's pages are coloured.
    var color: PageColor {
        get { PageColor(rawValue: colorSetting) ?? .color }
        set { colorSetting = newValue.rawValue }
    }

    /// The PDF's size and quality.
    var quality: PDFQuality {
        get { PDFQuality(rawValue: qualitySetting) ?? .standard }
        set { qualitySetting = newValue.rawValue }
    }

    // The settings are kept as their raw values: SwiftData lost a stored
    // `PageColor` on save and read it back as the default. The defaults let a
    // library from before the settings existed open without a migration step.
    private var colorSetting: String = PageColor.color.rawValue
    private var qualitySetting: String = PDFQuality.standard.rawValue

    init(title: String, createdAt: Date, pages: [ScanPage]) {
        self.title = title
        self.createdAt = createdAt
        self.pages = pages
        self.recognizedText = Self.searchableText(for: pages)
    }

    /// The text search looks through for `pages`.
    static func searchableText(for pages: [ScanPage]) -> String {
        pages.flatMap(\.visibleLines).map(\.text).joined(separator: "\n")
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

/// One page of a scan: the stored image's UUID, the text read from it, and how
/// it has been turned and cropped.
nonisolated struct ScanPage: Codable, Hashable, Sendable {
    var imageID: String
    /// The lines as recognised on the upright image, before any edit.
    var lines: [RecognizedLine]
    var turn: QuarterTurn = .none
    /// The part of the upright image to keep, normalized and bottom-left; nil keeps it all.
    var crop: NormalizedBox?

    init(imageID: String, lines: [RecognizedLine], turn: QuarterTurn = .none, crop: NormalizedBox? = nil) {
        self.imageID = imageID
        self.lines = lines
        self.turn = turn
        self.crop = crop
    }

    /// Pages saved before editing existed have no turn or crop, so those are
    /// read as absent rather than failing the whole library.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        imageID = try container.decode(String.self, forKey: .imageID)
        lines = try container.decode([RecognizedLine].self, forKey: .lines)
        turn = try container.decodeIfPresent(QuarterTurn.self, forKey: .turn) ?? .none
        crop = try container.decodeIfPresent(NormalizedBox.self, forKey: .crop)
    }

    /// The lines where they fall on the page as edited.
    var visibleLines: [RecognizedLine] {
        PageEdits.lines(lines, crop: crop, turn: turn)
    }
}
