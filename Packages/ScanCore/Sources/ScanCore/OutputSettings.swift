import Foundation

/// How a scan's pages are coloured in its PDF. The stored page stays in full colour.
public enum PageColor: String, Sendable, Codable, CaseIterable, Identifiable {
    case color
    case greyscale
    case blackAndWhite

    public var id: Self { self }
}

/// The size and quality of a scan's PDF: how many pixels each page keeps, and how hard its
/// image is compressed. The stored page stays at its original quality.
public enum PDFQuality: String, Sendable, Codable, CaseIterable, Identifiable {
    case small
    case standard
    case best

    public var id: Self { self }

    /// The most pixels a page keeps on its longer side; nil keeps the scan's own.
    ///
    /// On an 11-inch page, Small is about 150 pixels per inch, enough to read on a screen
    /// and to print plain text; Standard is about 220.
    public var maxLongSidePixels: Double? {
        switch self {
        case .small: 1650
        case .standard: 2400
        case .best: nil
        }
    }

    /// The JPEG compression quality, 0 to 1.
    public var jpegQuality: Double {
        switch self {
        case .small: 0.5
        case .standard: 0.7
        case .best: 0.9
        }
    }

    /// The pixel size to draw a page of `size` at: shrunk to `maxLongSidePixels`, never grown.
    public func pixelSize(for size: PageSize) -> PageSize {
        guard let limit = maxLongSidePixels else { return size }
        let longer = max(size.width, size.height)
        guard longer > limit else { return size }
        let scale = limit / longer
        return PageSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    }
}

/// Estimating a PDF's size from a few of its pages, so the estimate is quick for a long scan.
public enum SizeEstimate {

    /// Up to `limit` page indices spread evenly through `pageCount` pages, first and last included.
    public static func sampleIndices(pageCount: Int, limit: Int = 3) -> [Int] {
        guard pageCount > 0, limit > 0 else { return [] }
        guard pageCount > limit else { return Array(0..<pageCount) }
        guard limit > 1 else { return [0] }
        let step = Double(pageCount - 1) / Double(limit - 1)
        return (0..<limit).map { Int((Double($0) * step).rounded()) }
    }

    /// The whole PDF's size, scaled up from the size of a PDF of `sampleCount` of its pages.
    public static func bytes(sampleBytes: Int, sampleCount: Int, pageCount: Int) -> Int {
        guard sampleCount > 0 else { return 0 }
        return Int((Double(sampleBytes) * Double(pageCount) / Double(sampleCount)).rounded())
    }
}
