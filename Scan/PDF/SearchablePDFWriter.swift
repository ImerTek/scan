//
//  SearchablePDFWriter.swift
//  Scan
//

import CoreText
import ScanCore
import UIKit

/// A scanned page and the text recognised on it.
nonisolated struct ScannedPage: Sendable {
    let image: UIImage
    let lines: [RecognizedLine]
}

/// Writes scanned pages as a searchable PDF.
///
/// Each PDF page shows the scanned image exactly as it was, filling the page.
/// On top of it sits an invisible text layer: every recognised line, drawn in
/// the text rendering mode that paints nothing, sized and stretched to cover the
/// printed words. A reader can then search the PDF, and selecting text
/// highlights the print it stands for.
nonisolated enum SearchablePDFWriter {

    /// The font for the invisible layer. It is never seen, so it only needs to be
    /// present on every iPhone and cover the characters recognition returns;
    /// Core Text falls back to other fonts for anything Helvetica lacks.
    private static let fontName = "Helvetica"

    /// The whole PDF, one page per scanned page, in order.
    ///
    /// - Parameters:
    ///   - pages: The scanned pages
    ///   - paper: The paper whose longer side each page's longer side matches
    static func pdfData(for pages: [ScannedPage], paper: PageSize = .letter) -> Data {
        let defaultBounds = CGRect(x: 0, y: 0, width: paper.width, height: paper.height)
        let renderer = UIGraphicsPDFRenderer(bounds: defaultBounds)

        return renderer.pdfData { context in
            for page in pages {
                let imageSize = PageSize(width: page.image.size.width, height: page.image.size.height)
                let pageSize = PageGeometry.pageSize(forImage: imageSize, paper: paper)
                let bounds = CGRect(x: 0, y: 0, width: pageSize.width, height: pageSize.height)

                context.beginPage(withBounds: bounds, pageInfo: [:])
                page.image.draw(in: bounds)
                drawInvisibleText(page.lines, on: pageSize, in: context.cgContext)
            }
        }
    }

    /// Draws each line as invisible text over the place it was printed.
    ///
    /// The renderer's context measures from the top-left with y running down,
    /// as UIKit does. Core Text draws with y running up, so each line flips its
    /// own coordinates, from a baseline set its descent above the box's bottom.
    private static func drawInvisibleText(_ lines: [RecognizedLine], on page: PageSize, in context: CGContext) {
        guard let unitFont = UIFont(name: fontName, size: 1) else { return }
        let heightPerPoint = Double(unitFont.ascender - unitFont.descender)

        context.saveGState()
        context.setTextDrawingMode(.invisible)
        defer { context.restoreGState() }

        for line in lines {
            let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            let rect = PageGeometry.pageRect(for: line.box, on: page)
            let fontSize = PageGeometry.fontSize(forLineHeight: rect.height, heightPerPoint: heightPerPoint)
            guard fontSize > 0, let font = UIFont(name: fontName, size: fontSize) else { continue }

            let attributed = NSAttributedString(string: text, attributes: [.font: font])
            let ctLine = CTLineCreateWithAttributedString(attributed)
            let measuredWidth = CTLineGetTypographicBounds(ctLine, nil, nil, nil)
            let stretch = PageGeometry.horizontalScale(measuredWidth: measuredWidth, targetWidth: rect.width)

            context.saveGState()
            context.translateBy(x: rect.x, y: rect.y + rect.height + font.descender)
            context.scaleBy(x: stretch, y: -1)
            context.textMatrix = .identity
            context.textPosition = .zero
            CTLineDraw(ctLine, context)
            context.restoreGState()
        }
    }
}
