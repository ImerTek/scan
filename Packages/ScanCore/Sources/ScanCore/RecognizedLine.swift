import Foundation

/// One line of text that recognition found on a page, and where it sits.
///
/// The app maps Vision's results to this at the edge, so the PDF writer, and later the
/// library's search and page rotation, work with ScanCore's types and not Vision's.
public struct RecognizedLine: Sendable, Hashable {
    public var text: String
    /// Where the line sits, normalized to the upright image, origin at the bottom-left.
    public var box: NormalizedBox

    public init(text: String, box: NormalizedBox) {
        self.text = text
        self.box = box
    }
}
