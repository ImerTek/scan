//
//  PageRendererTests.swift
//  ScanTests
//

import Foundation
import ScanCore
import Testing
import UIKit
@testable import Scan

/// Checks the drawn pixels, so a turn the wrong way or a crop from the wrong
/// corner shows up here rather than on the owner's phone.
@MainActor
@Suite("Page renderer")
struct PageRendererTests {

    /// A white 400 × 600 page with a red square in its top-left corner.
    private func markedPage(orientation: UIImage.Orientation = .up) throws -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 600), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 600))
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        return UIImage(cgImage: try #require(image.cgImage), scale: 1, orientation: orientation)
    }

    /// The colour at a fraction of the way across and down the image.
    private func pixel(_ image: CGImage, x: Double, y: Double) -> (red: UInt8, green: UInt8, blue: UInt8) {
        var data = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let px = Double(image.width) * x
        let py = Double(image.height) * y
        // Draw the image so the wanted pixel lands on the 1 × 1 context; CG's y runs up.
        context.draw(image, in: CGRect(x: -px, y: py - Double(image.height) + 1, width: Double(image.width), height: Double(image.height)))
        return (data[0], data[1], data[2])
    }

    private func isRed(_ p: (red: UInt8, green: UInt8, blue: UInt8)) -> Bool {
        p.red > 200 && p.green < 80 && p.blue < 80
    }

    @Test("Turning clockwise moves the top-left corner to the top-right")
    func turnsClockwise() throws {
        let drawn = try #require(PageRenderer.render(try markedPage(), crop: nil, turn: .clockwise, color: .color))
        #expect(drawn.width == 600 && drawn.height == 400)
        #expect(isRed(pixel(drawn, x: 0.95, y: 0.05)), "marker should be top-right")
        #expect(!isRed(pixel(drawn, x: 0.05, y: 0.05)), "marker should have left the top-left")
    }

    @Test("Turning counter-clockwise moves the top-left corner to the bottom-left")
    func turnsCounterClockwise() throws {
        let drawn = try #require(PageRenderer.render(try markedPage(), crop: nil, turn: .counterClockwise, color: .color))
        #expect(isRed(pixel(drawn, x: 0.05, y: 0.95)), "marker should be bottom-left")
    }

    @Test("A page's orientation flag is applied before the edits")
    func honoursOrientationFlag() throws {
        // Flagged to be shown upside down: the marker displays bottom-right.
        let drawn = try #require(PageRenderer.render(try markedPage(orientation: .down), crop: nil, turn: .none, color: .color))
        #expect(isRed(pixel(drawn, x: 0.95, y: 0.95)))
    }

    @Test("A crop keeps the part of the page it names, measured from the bottom-left")
    func cropsFromTheBottomLeft() throws {
        // The top quarter, which holds the marker.
        let crop = NormalizedBox(x: 0, y: 0.75, width: 0.5, height: 0.25)
        let drawn = try #require(PageRenderer.render(try markedPage(), crop: crop, turn: .none, color: .color))
        #expect(drawn.width == 200 && drawn.height == 150)
        #expect(isRed(pixel(drawn, x: 0.1, y: 0.1)))
        #expect(!isRed(pixel(drawn, x: 0.9, y: 0.9)))
    }

    @Test("Greyscale and black and white are drawn with one channel")
    func greyPagesHaveOneChannel() throws {
        let page = try markedPage()
        for color in [PageColor.greyscale, .blackAndWhite] {
            let drawn = try #require(PageRenderer.render(page, crop: nil, turn: .none, color: color))
            #expect(drawn.colorSpace?.numberOfComponents == 1, "\(color)")
        }
    }

    /// Paper with its lower half in shadow, and a thin black rule across each half.
    private func shadowedPage() throws -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 400, height: 600), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
            UIColor(white: 0.6, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 300, width: 400, height: 300))
            UIColor.black.setFill()
            context.fill(CGRect(x: 40, y: 148, width: 320, height: 4))
            UIColor(white: 0.15, alpha: 1).setFill()
            context.fill(CGRect(x: 40, y: 448, width: 320, height: 4))
        }
    }

    @Test("Black and white keeps ink black and paper white, even in shadow")
    func blackAndWhiteFollowsTheShadow() throws {
        let drawn = try #require(PageRenderer.render(try shadowedPage(), crop: nil, turn: .none, color: .blackAndWhite))

        #expect(pixel(drawn, x: 0.5, y: 0.1).red == 255, "lit paper should be white")
        #expect(pixel(drawn, x: 0.5, y: 0.9).red == 255, "shadowed paper should be white")
        #expect(pixel(drawn, x: 0.5, y: 150.0 / 600).red == 0, "a rule on lit paper should be black")
        #expect(pixel(drawn, x: 0.5, y: 450.0 / 600).red == 0, "a rule in shadow should be black")
    }

    @Test("A quality preset shrinks a large page and leaves a small one alone")
    func qualityShrinksLargePages() throws {
        let large = UIGraphicsImageRenderer(size: CGSize(width: 2550, height: 3300), format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return format
        }()).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2550, height: 3300))
        }
        let small = try #require(PageRenderer.render(large, crop: nil, turn: .none, color: .color, quality: .small))
        #expect(small.height == 1650 && small.width == 1275)
        let best = try #require(PageRenderer.render(large, crop: nil, turn: .none, color: .color, quality: .best))
        #expect(best.height == 3300)

        let marked = try #require(PageRenderer.render(try markedPage(), crop: nil, turn: .none, color: .color, quality: .small))
        #expect(marked.height == 600)
    }
}
