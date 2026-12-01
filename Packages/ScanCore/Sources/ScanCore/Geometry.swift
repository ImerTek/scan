import Foundation

/// A size in PDF points. ScanCore's own type, so the package needs only Foundation.
public struct PageSize: Sendable, Hashable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

/// A rectangle. Which corner `x`/`y` measure from depends on where it came from:
/// `NormalizedBox` is bottom-left (Vision's convention), `PageRect` is top-left (UIKit's).
public struct PageRect: Sendable, Hashable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// A box as Vision reports it: each value 0...1 of the image, origin at the **bottom-left**.
public struct NormalizedBox: Sendable, Hashable, Codable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public extension NormalizedBox {
    /// The whole image.
    static let whole = NormalizedBox(x: 0, y: 0, width: 1, height: 1)

    /// The same box measured from the other vertical edge: bottom-left to top-left, or back.
    var flippedVertically: NormalizedBox {
        NormalizedBox(x: x, y: 1 - y - height, width: width, height: height)
    }

    var midX: Double { x + width / 2 }
    var midY: Double { y + height / 2 }
}

/// A page turned by a whole number of quarter turns, clockwise as the user sees it.
public enum QuarterTurn: Int, Sendable, CaseIterable, Codable {
    case none = 0
    case clockwise = 1
    case half = 2
    case counterClockwise = 3

    /// The result of turning this far, then one more quarter turn clockwise.
    public var turnedClockwise: QuarterTurn {
        QuarterTurn(rawValue: (rawValue + 1) % 4)!
    }

    /// The result of turning this far, then one more quarter turn counter-clockwise.
    public var turnedCounterClockwise: QuarterTurn {
        QuarterTurn(rawValue: (rawValue + 3) % 4)!
    }

    /// The turn that undoes this one.
    public var inverse: QuarterTurn {
        QuarterTurn(rawValue: (4 - rawValue) % 4)!
    }

    /// Whether this turn swaps a page's width and height.
    public var swapsSides: Bool {
        self == .clockwise || self == .counterClockwise
    }
}

public enum PageGeometry {

    /// Where a Vision box falls on a page, in points from the page's **top-left**.
    ///
    /// Vision measures from the bottom-left and in fractions of the image. The searchable
    /// PDF draws its page image to fill the whole page, so the fractions scale directly to
    /// the page size, and only the vertical axis flips.
    public static func pageRect(for box: NormalizedBox, on page: PageSize) -> PageRect {
        PageRect(
            x: box.x * page.width,
            y: (1 - box.y - box.height) * page.height,
            width: box.width * page.width,
            height: box.height * page.height
        )
    }

    /// The box's position after the image is turned, still normalized and bottom-left.
    ///
    /// Text is recognised once, on the upright image as scanned. When the user later turns
    /// the page, the stored boxes are turned with it instead of running recognition again.
    public static func rotate(_ box: NormalizedBox, by turn: QuarterTurn) -> NormalizedBox {
        switch turn {
        case .none:
            return box
        case .clockwise:
            // A point (x, y) measured from the bottom-left lands at (y, 1 - x).
            return NormalizedBox(x: box.y, y: 1 - box.x - box.width, width: box.height, height: box.width)
        case .half:
            return NormalizedBox(x: 1 - box.x - box.width, y: 1 - box.y - box.height, width: box.width, height: box.height)
        case .counterClockwise:
            // A point (x, y) lands at (1 - y, x).
            return NormalizedBox(x: 1 - box.y - box.height, y: box.x, width: box.height, height: box.width)
        }
    }

    /// The page size after turning an image of `size`.
    public static func rotate(_ size: PageSize, by turn: QuarterTurn) -> PageSize {
        turn.swapsSides ? PageSize(width: size.height, height: size.width) : size
    }

    /// A page for an image: the image's longer side matched to the longer side of `paper`,
    /// keeping the image's own proportions so nothing is stretched or cropped.
    public static func pageSize(forImage image: PageSize, paper: PageSize = .letter) -> PageSize {
        guard image.width > 0, image.height > 0 else { return paper }
        let paperLong = max(paper.width, paper.height)
        let scale = paperLong / max(image.width, image.height)
        return PageSize(width: image.width * scale, height: image.height * scale)
    }

    /// The font size at which a line of invisible text is as tall as the box it stands for.
    ///
    /// `heightPerPoint` is the font's ascender-to-descender height at a size of 1 point,
    /// about 1.15 for Helvetica. Returns 0 when there is nothing sensible to size, and the
    /// writer skips such a line.
    public static func fontSize(forLineHeight lineHeight: Double, heightPerPoint: Double) -> Double {
        guard lineHeight > 0, heightPerPoint > 0 else { return 0 }
        return lineHeight / heightPerPoint
    }

    /// How much to stretch invisible text sideways so it spans the line it stands for.
    ///
    /// `measuredWidth` is the text's natural width at the font size chosen for the line's
    /// height. Returns 1 when there is nothing sensible to measure.
    public static func horizontalScale(measuredWidth: Double, targetWidth: Double) -> Double {
        guard measuredWidth > 0, targetWidth > 0 else { return 1 }
        return targetWidth / measuredWidth
    }
}

public extension PageSize {
    /// US Letter, the default paper size in Canada: 8.5 × 11 inches at 72 points per inch.
    static let letter = PageSize(width: 612, height: 792)
}
