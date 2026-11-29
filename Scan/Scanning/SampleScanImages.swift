//
//  SampleScanImages.swift
//  Scan
//
//  Created by Claude Code on 2026-09-13.
//  Carried over from GFPriceChecker (MIT): the drawing primitives and the
//  receipt. The shelf tags are replaced by a letter.
//

#if DEBUG
import UIKit

/// Synthetic documents, drawn at runtime, for driving the scan flow where there
/// is no camera.
///
/// The Simulator's `VNDocumentCameraViewController` never returns an image, so
/// `SubstituteScannerView` offers these in the camera's place, and the tests
/// build searchable PDFs from them.
///
/// They are *drawn*, not bundled, for three reasons: nothing binary lands in the
/// repo, the text is crisp enough that Vision reads it at high confidence every
/// time, and a new sample is a struct literal rather than a photo shoot.
///
/// The two kinds match the scans the app is checked against on a device: a
/// multi-page letter and a receipt. Names and addresses are invented. These
/// images can end up on screen in recordings, so nothing real is put in a frame
/// the project does not own.
enum SampleScanImages {

    // MARK: - Content

    /// A typed letter. The first page carries the letterhead.
    struct Letter: Sendable {
        let sender: String
        let senderAddress: String
        let date: String
        let salutation: String
        /// The body, page by page, a paragraph per string.
        let pages: [[String]]
        let closing: String
    }

    /// A shop receipt.
    struct Receipt: Sendable {
        struct Line: Sendable {
            let name: String
            /// Bare amount without a currency symbol, as receipts print it.
            let amount: String
        }

        let store: String
        let address: String
        let city: String
        let date: String
        let time: String
        let lines: [Line]
        let subtotal: String
        let tax: String
        let total: String
    }

    // MARK: - Catalog

    static let libraryLetter = Letter(
        sender: "Fernhollow Public Library",
        senderAddress: "88 Birch Lane, Fernhollow ON  K0L 2H0",
        date: "November 20, 2026",
        salutation: "Dear Member,",
        pages: [
            [
                "Thank you for another year with the library. Your membership renewal is due at the end of this month, and you can renew at the front desk or by telephone.",
                "Our reading room will be closed on Thursday mornings during December while the heating is replaced. Afternoon and evening hours are unchanged.",
                "Please return any borrowed equipment, such as the reading lamps and the seed library trays, before the closure."
            ],
            [
                "In January we will hold a lantern making workshop for families on Saturday afternoons. Places are limited, so please sign up early.",
                "We are also looking for volunteers to help sort donated books in the spring. If you can give two hours a week, we would be glad to hear from you."
            ]
        ],
        closing: "Yours sincerely,\nMargaret Ellery\nBranch Librarian"
    )

    static let cornerPantryReceipt = Receipt(
        store: "CORNER PANTRY",
        address: "412 HARBOUR ROAD",
        city: "FERNHOLLOW ON  K0L 2H0",
        date: "2026-11-14",
        time: "14:32",
        lines: [
            .init(name: "OAT BREAD", amount: "4.49"),
            .init(name: "APPLES 1.2 KG", amount: "5.27"),
            .init(name: "CHEDDAR CHEESE", amount: "7.99"),
            .init(name: "TEA BAGS", amount: "3.89")
        ],
        subtotal: "$21.64",
        tax: "$0.00",
        total: "$21.64"
    )

    /// Everything offered in `SubstituteScannerView`.
    @MainActor
    static var catalog: [Sample] {
        [
            Sample(id: "letter",
                   title: "Letter",
                   detail: "One page",
                   pages: { [letterPage(libraryLetter, page: 0)] }),
            Sample(id: "letter-two-pages",
                   title: "Two-Page Letter",
                   detail: "Two pages",
                   pages: { letterPages(libraryLetter) }),
            Sample(id: "receipt",
                   title: "Receipt",
                   detail: "\(cornerPantryReceipt.store.capitalized) · \(cornerPantryReceipt.lines.count) items · \(cornerPantryReceipt.total)",
                   pages: { [receipt(cornerPantryReceipt)] })
        ]
    }

    /// One entry in the substitute scanner's picker. The pages are drawn on
    /// demand so opening the sheet does not render them all.
    @MainActor
    struct Sample: Identifiable {
        let id: String
        let title: String
        let detail: String
        let pages: @MainActor () -> [UIImage]
    }

    // MARK: - Letter Rendering

    private enum LetterLayout {
        /// US Letter's proportions at 150 dots per inch.
        static let size = CGSize(width: 1275, height: 1650)
        static let margin: CGFloat = 130
        static let body: CGFloat = 34
    }

    /// Every page of a letter.
    @MainActor
    static func letterPages(_ letter: Letter) -> [UIImage] {
        letter.pages.indices.map { letterPage(letter, page: $0) }
    }

    /// Draws one page of a letter: the letterhead on the first page, the closing
    /// on the last, and a page number on the rest.
    @MainActor
    static func letterPage(_ letter: Letter, page index: Int) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: LetterLayout.size)
        return renderer.image { context in
            let bounds = CGRect(origin: .zero, size: LetterLayout.size)
            paper(in: context.cgContext, bounds: bounds)

            let content = bounds.insetBy(dx: LetterLayout.margin, dy: LetterLayout.margin)
            let bodyFont = UIFont(name: "Georgia", size: LetterLayout.body)
                ?? .systemFont(ofSize: LetterLayout.body)
            var y = content.minY

            @MainActor func block(_ text: String, font: UIFont, color: UIColor = .black,
                       alignment: NSTextAlignment = .left, after spacing: CGFloat) {
                y += draw(text, font: font, color: color,
                          in: CGRect(x: content.minX, y: y, width: content.width, height: content.maxY - y),
                          alignment: alignment)
                y += spacing
            }

            if index == 0 {
                block(letter.sender, font: .systemFont(ofSize: 52, weight: .bold), after: 8)
                block(letter.senderAddress, font: .systemFont(ofSize: 28), color: .darkGray, after: 30)
                rule(in: context.cgContext, y: y, from: content.minX, to: content.maxX)
                y += 60
                block(letter.date, font: bodyFont, alignment: .right, after: 50)
                block(letter.salutation, font: bodyFont, after: 30)
            } else {
                block("Page \(index + 1)", font: .systemFont(ofSize: 26), color: .darkGray,
                      alignment: .right, after: 60)
            }

            for paragraph in letter.pages[index] {
                block(paragraph, font: bodyFont, after: 30)
            }

            if index == letter.pages.count - 1 {
                y += 20
                block(letter.closing, font: bodyFont, after: 0)
            }
        }
    }

    // MARK: - Receipt Rendering

    private enum ReceiptLayout {
        static let size = CGSize(width: 900, height: 1500)
        static let margin: CGFloat = 70
        static let body: CGFloat = 34
        static let lineHeight: CGFloat = 52
    }

    /// Draws a receipt: label at the left margin, bare amount right-aligned at
    /// the right one, the way receipts actually print.
    @MainActor
    static func receipt(_ receipt: Receipt) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: ReceiptLayout.size)
        return renderer.image { context in
            let bounds = CGRect(origin: .zero, size: ReceiptLayout.size)
            paper(in: context.cgContext, bounds: bounds)

            let content = bounds.insetBy(dx: ReceiptLayout.margin, dy: ReceiptLayout.margin)
            var y = content.minY

            y += draw(receipt.store,
                      font: .monospacedSystemFont(ofSize: 62, weight: .bold),
                      color: .black,
                      in: CGRect(x: content.minX, y: y, width: content.width, height: 90),
                      alignment: .center)
            y += 10

            for line in [receipt.address, receipt.city] {
                y += draw(line,
                          font: .monospacedSystemFont(ofSize: ReceiptLayout.body, weight: .regular),
                          color: .black,
                          in: CGRect(x: content.minX, y: y, width: content.width, height: 60),
                          alignment: .center)
            }
            y += 30

            y += draw("\(receipt.date) \(receipt.time)",
                      font: .monospacedSystemFont(ofSize: ReceiptLayout.body, weight: .regular),
                      color: .black,
                      in: CGRect(x: content.minX, y: y, width: content.width, height: 60),
                      alignment: .center)
            y += 30

            rule(in: context.cgContext, y: y, from: content.minX, to: content.maxX)
            y += 30

            for line in receipt.lines {
                drawRow(line.name, line.amount, y: y, in: content, weight: .regular)
                y += ReceiptLayout.lineHeight
            }

            y += 20
            rule(in: context.cgContext, y: y, from: content.minX, to: content.maxX)
            y += 30

            drawRow("SUBTOTAL", receipt.subtotal, y: y, in: content, weight: .regular)
            y += ReceiptLayout.lineHeight
            drawRow("TAX", receipt.tax, y: y, in: content, weight: .regular)
            y += ReceiptLayout.lineHeight + 10

            drawRow("TOTAL", receipt.total, y: y, in: content, weight: .bold)
            y += ReceiptLayout.lineHeight + 40

            _ = draw("THANK YOU FOR SHOPPING",
                     font: .monospacedSystemFont(ofSize: 34, weight: .regular),
                     color: .darkGray,
                     in: CGRect(x: content.minX, y: y, width: content.width, height: 60),
                     alignment: .center)
        }
    }

    /// Draws a receipt row in two columns. Real receipts print the amount bare;
    /// the symbol, if it appears at all, is in the header.
    @MainActor
    private static func drawRow(
        _ label: String,
        _ amount: String,
        y: CGFloat,
        in content: CGRect,
        weight: UIFont.Weight
    ) {
        let font = UIFont.monospacedSystemFont(ofSize: ReceiptLayout.body, weight: weight)
        let row = CGRect(x: content.minX, y: y,
                         width: content.width, height: ReceiptLayout.lineHeight)
        let bare = amount.replacingOccurrences(of: "$", with: "")
        _ = draw(label, font: font, color: .black, in: row, alignment: .left)
        _ = draw(bare, font: font, color: .black, in: row, alignment: .right)
    }

    // MARK: - Drawing Primitives

    /// Fills the page and outlines it, so the scan reads as a piece of paper
    /// rather than as a screenshot.
    @MainActor
    private static func paper(in context: CGContext, bounds: CGRect) {
        context.setFillColor(UIColor(white: 0.98, alpha: 1).cgColor)
        context.fill(bounds)
        context.setStrokeColor(UIColor(white: 0.75, alpha: 1).cgColor)
        context.setLineWidth(6)
        context.stroke(bounds.insetBy(dx: 3, dy: 3))
    }

    @MainActor
    private static func rule(in context: CGContext, y: CGFloat, from minX: CGFloat, to maxX: CGFloat) {
        context.setStrokeColor(UIColor(white: 0.7, alpha: 1).cgColor)
        context.setLineWidth(3)
        context.move(to: CGPoint(x: minX, y: y))
        context.addLine(to: CGPoint(x: maxX, y: y))
        context.strokePath()
    }

    /// Draws text into `rect` and returns the height it actually used, so callers
    /// can stack elements without hard-coding where a wrapped line lands.
    @MainActor
    @discardableResult
    private static func draw(
        _ text: String,
        font: UIFont,
        color: UIColor,
        in rect: CGRect,
        alignment: NSTextAlignment = .left
    ) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = font.pointSize * 0.3

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]

        let attributed = NSAttributedString(string: text, attributes: attributes)
        attributed.draw(with: rect, options: [.usesLineFragmentOrigin], context: nil)

        let used = attributed.boundingRect(
            with: CGSize(width: rect.width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin],
            context: nil
        )
        return ceil(used.height)
    }
}
#endif
