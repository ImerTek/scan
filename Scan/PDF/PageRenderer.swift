//
//  PageRenderer.swift
//  Scan
//

import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import ScanCore
import UIKit
import UniformTypeIdentifiers

/// Draws a stored page as it should look: cropped, turned, coloured and sized.
///
/// Every edit and setting is applied here, when the page is drawn, so the
/// stored image stays the original and any edit can be changed again later.
/// The PDF, the thumbnails and the full-screen page all come through here, so
/// what the user sees is what they share.
nonisolated enum PageRenderer {

    /// Core Image contexts are expensive to make and safe to share across threads.
    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// The page as edited and coloured.
    ///
    /// - Parameters:
    ///   - image: The stored page, or its thumbnail; crops are fractions, so either works
    ///   - quality: Shrinks the page to the preset's pixel limit; nil keeps every pixel
    /// - Returns: The drawn page, or nil if the image has no bitmap to draw
    static func render(
        _ image: UIImage,
        crop: NormalizedBox?,
        turn: QuarterTurn,
        color: PageColor,
        quality: PDFQuality? = nil
    ) -> CGImage? {
        guard let cgImage = image.cgImage else { return nil }

        // Upright, the way recognition saw it, with its corner at the origin.
        var page = atOrigin(CIImage(cgImage: cgImage).oriented(CGImagePropertyOrientation(image.imageOrientation)))

        // Core Image measures from the bottom-left, as the crop does.
        if let crop {
            let whole = page.extent
            let rect = CGRect(
                x: crop.x * whole.width, y: crop.y * whole.height,
                width: crop.width * whole.width, height: crop.height * whole.height
            ).integral.intersection(whole)
            page = atOrigin(page.cropped(to: rect))
        }

        if let orientation = turn.orientation {
            page = atOrigin(page.oriented(orientation))
        }

        if let quality {
            let size = PageSize(width: page.extent.width, height: page.extent.height)
            let target = quality.pixelSize(for: size)
            if target != size {
                let scale = CIFilter.lanczosScaleTransform()
                scale.inputImage = page
                scale.scale = Float(target.height / size.height)
                scale.aspectRatio = Float((target.width / size.width) / (target.height / size.height))
                if let scaled = scale.outputImage {
                    page = atOrigin(scaled)
                }
            }
        }

        let isGrey = color != .color
        switch color {
        case .color:
            break
        case .greyscale:
            page = greyscale(page)
        case .blackAndWhite:
            page = blackAndWhite(greyscale(page))
        }

        // A grey page is drawn with one channel, so its JPEG is a third the size.
        let extent = CGRect(origin: .zero, size: CGSize(width: page.extent.width.rounded(), height: page.extent.height.rounded()))
        return context.createCGImage(
            page,
            from: extent,
            format: isGrey ? .L8 : .RGBA8,
            colorSpace: isGrey ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)
        )
    }

    /// The page as it's shown on screen, drawn off the main actor.
    @concurrent
    static func preview(_ image: UIImage, crop: NormalizedBox?, turn: QuarterTurn, color: PageColor) async -> UIImage? {
        render(image, crop: crop, turn: turn, color: color).map { UIImage(cgImage: $0) }
    }

    /// The page as it goes into the PDF: drawn at the scan's settings and
    /// compressed to JPEG, with its text moved to match the edits.
    ///
    /// The image keeps its JPEG data, which the PDF embeds as it is, so the
    /// quality preset decides the PDF's size.
    static func pdfPage(
        _ image: UIImage,
        lines: [RecognizedLine],
        crop: NormalizedBox?,
        turn: QuarterTurn,
        color: PageColor,
        quality: PDFQuality
    ) -> ScannedPage? {
        guard let drawn = render(image, crop: crop, turn: turn, color: color, quality: quality),
              let jpeg = jpegData(drawn, quality: quality.jpegQuality),
              let provider = CGDataProvider(data: jpeg as CFData),
              let compressed = CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }

        return ScannedPage(
            image: UIImage(cgImage: compressed),
            lines: PageEdits.lines(lines, crop: crop, turn: turn)
        )
    }

    private static func jpegData(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    private static func greyscale(_ image: CIImage) -> CIImage {
        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = 0
        return controls.outputImage ?? image
    }

    /// Ink black and paper white, judged against each pixel's surroundings.
    ///
    /// One threshold for the whole page turns a shadowed corner black, so a
    /// pixel is ink when it's clearly darker than the blurred page around it,
    /// or dark outright, which keeps the inside of a thick black shape black.
    /// (`CIColorThresholdOtsu` was tried first; it returned an all-black page.)
    private static func blackAndWhite(_ grey: CIImage) -> CIImage {
        let extent = grey.extent
        let surroundings = grey.clampedToExtent()
            .applyingGaussianBlur(sigma: max(extent.width, extent.height) / 60)
            .cropped(to: extent)

        // Core Image works in linear light, so these are darker than they look
        // as sRGB: 0.1 is about 35% grey.
        let darkerThanSurroundings = CIFilter.subtractBlendMode()
        darkerThanSurroundings.inputImage = grey
        darkerThanSurroundings.backgroundImage = surroundings
        let contrastInk = threshold(darkerThanSurroundings.outputImage, at: 0.1)

        let darkInk = threshold(grey, at: 0.1)?.applyingFilter("CIColorInvert")

        let ink = CIFilter.maximumCompositing()
        ink.inputImage = contrastInk
        ink.backgroundImage = darkInk
        guard let inkMask = ink.outputImage else { return grey }
        return inkMask.applyingFilter("CIColorInvert").cropped(to: extent)
    }

    /// White where `image` is brighter than `level`, black elsewhere.
    private static func threshold(_ image: CIImage?, at level: Float) -> CIImage? {
        let filter = CIFilter.colorThreshold()
        filter.inputImage = image
        filter.threshold = level
        return filter.outputImage
    }

    /// Moves an image so its extent starts at the origin. Orienting, cropping
    /// and scaling can each leave it elsewhere.
    private static func atOrigin(_ image: CIImage) -> CIImage {
        image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))
    }
}

private extension QuarterTurn {
    /// The orientation that turns an upright image this way, or nil for none.
    ///
    /// An orientation names how the stored pixels are turned from upright, so
    /// `.right` (stored a quarter turn counter-clockwise) is the one that turns
    /// them clockwise to display.
    nonisolated var orientation: CGImagePropertyOrientation? {
        switch self {
        case .none: nil
        case .clockwise: .right
        case .half: .down
        case .counterClockwise: .left
        }
    }
}

extension CGImagePropertyOrientation {
    /// The ImageIO orientation that matches a UIKit one. The two enums name the
    /// same eight orientations with different raw values.
    nonisolated init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
