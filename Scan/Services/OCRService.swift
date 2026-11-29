//
//  OCRService.swift
//  Scan
//
//  Created by Claude Code on 2025-12-27.
//  Carried over from GFPriceChecker (MIT): extractText(from:) only. It now
//  reads the page with RecognizeDocumentsRequest instead of
//  VNRecognizeTextRequest, runs off the main actor, honours the image's
//  orientation, and returns ScanCore lines.
//

import ImageIO
import ScanCore
import UIKit
import Vision

/// Recognises the text on a scanned page with Vision.
nonisolated enum OCRService {

    /// Extracts every line of text from an image.
    ///
    /// Runs on a background thread: recognition takes around a second a page,
    /// which would otherwise freeze the screen.
    ///
    /// The image's orientation is passed to Vision, so the boxes come back
    /// relative to the image as it is drawn. A photo from the library is often
    /// stored sideways with an orientation flag, and without this its text layer
    /// would be laid across the page at right angles to the print.
    ///
    /// `RecognizeDocumentsRequest` was chosen over the line-by-line
    /// `VNRecognizeTextRequest` after comparing the two on real scans.
    ///
    /// - Parameter image: The page to read
    /// - Returns: Each recognised line with its box, in Vision's reading order
    /// - Throws: OCRError if recognition fails
    @concurrent
    static func extractText(from image: UIImage) async throws -> [RecognizedLine] {
        guard let cgImage = image.cgImage else {
            throw OCRError.invalidImage
        }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        var request = RecognizeDocumentsRequest()
        request.textRecognitionOptions.recognitionLanguages = [Locale.Language(identifier: "en-US")]
        request.textRecognitionOptions.useLanguageCorrection = true

        let observations: [DocumentObservation]
        do {
            observations = try await request.perform(on: cgImage, orientation: orientation)
        } catch {
            throw OCRError.recognitionFailed(error)
        }

        return observations.flatMap(\.document.text.lines).compactMap { line in
            guard let text = line.topCandidates(1).first?.string else { return nil }
            let box = line.boundingBox
            return RecognizedLine(
                text: text,
                box: NormalizedBox(x: box.origin.x, y: box.origin.y, width: box.width, height: box.height)
            )
        }
    }
}

// MARK: - Error Types

enum OCRError: LocalizedError {
    case invalidImage
    case recognitionFailed(Error)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "The page image is invalid or cannot be processed"
        case .recognitionFailed(let error):
            return "Text recognition failed: \(error.localizedDescription)"
        }
    }
}

// MARK: - Orientation

private extension CGImagePropertyOrientation {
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
