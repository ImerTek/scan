import Foundation

/// How a page is changed when it's drawn: cropped, then turned.
///
/// Edits never touch the stored image. The crop is measured on the upright image as scanned,
/// before any turn, so turning a cropped page keeps the same part of the paper. The text
/// recognised on the original is moved to match, so a page is never read twice.
public enum PageEdits {

    /// The smallest crop, as a fraction of each side, so a handle can't collapse the page.
    public static let minimumCropSide = 0.05

    /// The recognised lines as they fall on the edited page: cropped, then turned.
    ///
    /// A line stays when its centre is inside the crop, and its box is trimmed to the crop;
    /// a line whose centre was cut off is dropped, so the text layer and search only hold
    /// what can be seen.
    public static func lines(_ lines: [RecognizedLine], crop: NormalizedBox?, turn: QuarterTurn) -> [RecognizedLine] {
        lines.compactMap { line in
            var box = line.box
            if let crop {
                guard let inside = PageEdits.box(box, inCrop: crop) else { return nil }
                box = inside
            }
            return RecognizedLine(text: line.text, box: PageGeometry.rotate(box, by: turn))
        }
    }

    /// Where `box` falls within `crop`, both normalized and bottom-left, re-measured as a
    /// fraction of the crop. Nil when the box's centre is outside the crop.
    public static func box(_ box: NormalizedBox, inCrop crop: NormalizedBox) -> NormalizedBox? {
        guard crop.width > 0, crop.height > 0,
              box.midX >= crop.x, box.midX <= crop.x + crop.width,
              box.midY >= crop.y, box.midY <= crop.y + crop.height
        else { return nil }

        let minX = max(box.x, crop.x)
        let minY = max(box.y, crop.y)
        let maxX = min(box.x + box.width, crop.x + crop.width)
        let maxY = min(box.y + box.height, crop.y + crop.height)
        return NormalizedBox(
            x: (minX - crop.x) / crop.width,
            y: (minY - crop.y) / crop.height,
            width: (maxX - minX) / crop.width,
            height: (maxY - minY) / crop.height
        )
    }

    /// The size of the edited page, for an image of `size` before any edit.
    public static func size(ofImage size: PageSize, crop: NormalizedBox?, turn: QuarterTurn) -> PageSize {
        let cropped = crop.map { PageSize(width: size.width * $0.width, height: size.height * $0.height) } ?? size
        return PageGeometry.rotate(cropped, by: turn)
    }

    /// The crop as the crop screen shows it: on the turned page, measured from the
    /// **top-left**, as SwiftUI lays it out. No crop is the whole page.
    public static func displayedCrop(_ crop: NormalizedBox?, turn: QuarterTurn) -> NormalizedBox {
        PageGeometry.rotate(crop ?? .whole, by: turn).flippedVertically
    }

    /// The crop to keep for a rectangle drawn on the crop screen, the inverse of
    /// `displayedCrop`. The rectangle is clamped to the page and to `minimumCropSide`.
    /// Returns nil when it covers the whole page, so an uncropped page stores no crop.
    public static func crop(fromDisplayed rect: NormalizedBox, turn: QuarterTurn) -> NormalizedBox? {
        let clamped = clamp(rect)
        let tolerance = 0.002
        if clamped.x < tolerance, clamped.y < tolerance,
           clamped.width > 1 - 2 * tolerance, clamped.height > 1 - 2 * tolerance {
            return nil
        }
        return PageGeometry.rotate(clamped.flippedVertically, by: turn.inverse)
    }

    /// `rect` kept inside the page, and no smaller than `minimumCropSide` on either side.
    public static func clamp(_ rect: NormalizedBox) -> NormalizedBox {
        let width = min(max(rect.width, minimumCropSide), 1)
        let height = min(max(rect.height, minimumCropSide), 1)
        let x = min(max(rect.x, 0), 1 - width)
        let y = min(max(rect.y, 0), 1 - height)
        return NormalizedBox(x: x, y: y, width: width, height: height)
    }

    /// A corner of the crop rectangle on the crop screen.
    public enum Corner: Sendable, CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight

        var movesLeftEdge: Bool { self == .topLeft || self == .bottomLeft }
        var movesTopEdge: Bool { self == .topLeft || self == .topRight }
    }

    /// The crop screen's rectangle (top-left, normalized) after dragging `corner` by `dx`, `dy`
    /// as fractions of the page. The opposite corner stays put; the rectangle stays on the page
    /// and no smaller than `minimumCropSide`.
    public static func drag(_ corner: Corner, of rect: NormalizedBox, dx: Double, dy: Double) -> NormalizedBox {
        var left = rect.x, right = rect.x + rect.width
        var top = rect.y, bottom = rect.y + rect.height
        if corner.movesLeftEdge {
            left = min(max(left + dx, 0), right - minimumCropSide)
        } else {
            right = max(min(right + dx, 1), left + minimumCropSide)
        }
        if corner.movesTopEdge {
            top = min(max(top + dy, 0), bottom - minimumCropSide)
        } else {
            bottom = max(min(bottom + dy, 1), top + minimumCropSide)
        }
        return NormalizedBox(x: left, y: top, width: right - left, height: bottom - top)
    }

    /// The rectangle moved by `dx`, `dy`, stopping at the page's edges.
    public static func move(_ rect: NormalizedBox, dx: Double, dy: Double) -> NormalizedBox {
        clamp(NormalizedBox(x: rect.x + dx, y: rect.y + dy, width: rect.width, height: rect.height))
    }
}
